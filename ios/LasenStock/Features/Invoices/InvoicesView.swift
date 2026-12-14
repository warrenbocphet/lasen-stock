import SwiftUI
import PhotosUI
import VisionKit
import UserNotifications
import UniformTypeIdentifiers
import FirebaseFirestore
import LasenCore

/// Live invoices for the last two weeks of deliveries.
@MainActor
@Observable
final class InvoicesModel {
    private(set) var invoices: [InvoiceDoc] = []
    private(set) var isLoaded = false
    @ObservationIgnored private var listener: ListenerRegistration?

    func start(restaurant: DocumentReference, from: LocalDate) {
        listener?.remove()
        listener = restaurant.collection("invoices").whereField("deliveryTradingDate", isGreaterThanOrEqualTo: from.iso)
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { try? $0.data(as: InvoiceDoc.self) } ?? []
                Task { @MainActor in
                    self?.invoices = v.sorted { ($0.scannedAt ?? .distantPast) > ($1.scannedAt ?? .distantPast) }
                    self?.isLoaded = true
                }
            }
    }

    func stop() { listener?.remove() }

    func on(_ date: LocalDate) -> [InvoiceDoc] { invoices.filter { $0.deliveryTradingDate == date } }

    /// "1 ready to check · 1 reading…"
    nonisolated static func summary(_ list: [InvoiceDoc]) -> (ready: Int, reading: Int) {
        (list.filter { $0.status == .ready }.count,
         list.filter { [.uploading, .queued, .reading].contains($0.status) }.count)
    }
}

/// "Today's invoices" (SPEC §10.6), opened from the Opening count.
struct InvoicesView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(InvoicesModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let deliveryDate: LocalDate
    var incomingPDF: Data? = nil

    @State private var showOptions = false
    @State private var showNotice = false
    @State private var pendingAction: ScanSource?
    @State private var showScanner = false
    @State private var showPhotos = false
    @State private var showPDF = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var opened: String?
    @State private var sendNote: String?
    @State private var handledIncoming = false

    enum ScanSource { case scanner, photos, pdf }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Deliveries for \(deliveryDate.short). Nothing changes stock until a person checks and confirms.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    if let sendNote { MessageBox(notice: Notice(text: sendNote, tone: .neutral)) }
                    let byDate = Dictionary(grouping: model.invoices, by: \.deliveryTradingDate)
                    if !model.isLoaded {
                        SkeletonRows(count: 2)
                    } else if model.invoices.isEmpty {
                        EmptyStateView(systemImage: "doc.text.viewfinder", title: "No invoices yet",
                                       message: "Scan a supplier invoice when a delivery arrives.")
                    }
                    ForEach(byDate.keys.sorted(by: >), id: \.self) { date in
                        Text(date == deliveryDate ? "\(date.short) · this delivery day" : date.short)
                            .font(.footnote.weight(.semibold)).textCase(.uppercase).foregroundStyle(Theme.muted)
                        VStack(spacing: 0) {
                            ForEach(Array(byDate[date]!.enumerated()), id: \.element.id) { i, inv in
                                Button { opened = inv.id } label: { InvoiceRow(invoice: inv) }
                                    .buttonStyle(.plain)
                                    .overlay(alignment: .top) { if i > 0 { Rectangle().fill(Theme.line).frame(height: 1) } }
                            }
                        }
                        .card()
                    }
                }
                .screenPadding()
                .padding(.vertical, 12)
            }
            .background(Theme.bg)
            .safeAreaInset(edge: .bottom) {
                Button {
                    showOptions = true
                } label: {
                    Label("Scan a delivery invoice", systemImage: "doc.viewfinder")
                }
                .buttonStyle(.main)
                // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                .confirmationDialog("Scan a delivery invoice", isPresented: $showOptions) {
                    if VNDocumentCameraViewController.isSupported {
                        Button("Scan document (several pages)") { start(.scanner) }
                    }
                    Button("Choose from Photos") { start(.photos) }
                    Button("Open a PDF invoice") { start(.pdf) }
                }
                .padding(.horizontal, Theme.margin)
            }
            .navigationTitle("Today's invoices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } } }
            .sheet(isPresented: $showNotice) {
                AINoticeView {
                    session.acceptAINotice()
                    showNotice = false
                    if let a = pendingAction { Task { try? await Task.sleep(for: .milliseconds(500)); open(a) } }
                }
            }
            .fullScreenCover(isPresented: $showScanner) {
                DocumentScanner { images in
                    showScanner = false
                    send(images: images)
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 10, matching: .images)
            .fileImporter(isPresented: $showPDF, allowedContentTypes: [.pdf]) { result in
                guard case .success(let url) = result else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) { send(pdf: data) }
            }
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    var images: [UIImage] = []
                    for item in items {
                        if let d = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: d) { images.append(img) }
                    }
                    photoItems = []
                    send(images: images)
                }
            }
            .navigationDestination(item: $opened) { id in InvoiceReviewView(invoiceId: id) }
            .onAppear {
                #if DEBUG
                if let id = ProcessInfo.processInfo.environment["LASEN_TEST_INVOICES"], id != "list" { opened = id }
                #endif
                if let incomingPDF, !handledIncoming {
                    handledIncoming = true
                    if session.hasAcceptedAINotice { send(pdf: incomingPDF) } else { showNotice = true }
                }
            }
        }
    }

    // MARK: Scanning

    private func start(_ source: ScanSource) {
        if session.hasAcceptedAINotice {
            open(source)
        } else {
            pendingAction = source
            showNotice = true
        }
    }

    private func open(_ source: ScanSource) {
        switch source {
        case .scanner: showScanner = true
        case .photos: showPhotos = true
        case .pdf: showPDF = true
        }
    }

    private func send(images: [UIImage]) {
        let pages = images.compactMap { Photos.jpeg($0, maxLongEdge: 2000) }
        guard !pages.isEmpty else { return }
        enqueue(pages: pages, isPDF: false)
    }

    private func send(pdf: Data) { enqueue(pages: [pdf], isPDF: true) }

    private func enqueue(pages: [Data], isPDF: Bool) {
        guard let rid = session.restaurantId else { return }
        let id = writer.newId(in: "invoices")
        writer.createInvoice(id: id, deliveryDate: deliveryDate, pageCount: isPDF ? 1 : pages.count, isPDF: isPDF)
        do {
            _ = try InvoiceUploader.shared.enqueue(restaurantId: rid, invoiceId: id, pages: pages, isPDF: isPDF)
            sendNote = "Sent. Claude is reading it — you'll get a notification when it's ready to check. You can leave this screen."
        } catch {
            sendNote = "Couldn't save the scan on this phone. Try again."
        }
        Task {
            // Ask for notifications now, when it's clear why (spec §8 step 3).
            let center = UNUserNotificationCenter.current()
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            }
        }
    }
}

struct InvoiceRow: View {
    @Environment(RestaurantStore.self) private var store
    let invoice: InvoiceDoc

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: invoice.isPDF == true ? "doc.richtext" : "doc.text.image")
                    .font(.title2).foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 52)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 8))
                if let n = invoice.pageCount, n > 1 {
                    Text("\(n)").font(.caption2.bold()).foregroundStyle(.white)
                        .padding(4).background(Theme.ink, in: Circle()).offset(x: 4, y: 4)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(invoice.title).font(.headline).foregroundStyle(Theme.ink)
                Text(subtitle).font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(invoice.status.label)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .foregroundStyle(fg).background(bg, in: Capsule())
        }
        .padding(12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        var parts: [String] = []
        if let n = invoice.lineCount { parts.append("\(n) lines") }
        if let by = invoice.scannedBy, let at = invoice.scannedAt {
            parts.append("scanned by \(store.member(by)?.name ?? "someone") \(TimeOfDayText.time(at))")
        }
        if invoice.status == .failed, let r = invoice.failureReason { parts = [r] }
        if invoice.status == .uploading { parts = ["No connection. Saved on this phone and will send when you're back online."] }
        return parts.joined(separator: " · ")
    }

    private var fg: Color {
        switch invoice.status {
        case .ready: Theme.onApp
        case .confirmed: Theme.ok
        case .failed: Theme.bad
        default: Theme.muted
        }
    }

    private var bg: Color {
        switch invoice.status {
        case .ready: Theme.app
        case .confirmed: Theme.okSoft
        case .failed: Theme.badSoft
        default: Theme.fill
        }
    }
}

/// First-scan notice (Apple 5.1.2(i)): invoices are sent to an outside AI to be read.
struct AINoticeView: View {
    @Environment(\.dismiss) private var dismiss
    let accept: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 44)).foregroundStyle(Theme.app)
            Text("Invoices are read by AI").font(.title2.bold())
            VStack(alignment: .leading, spacing: 10) {
                Label("Invoice photos and PDFs are sent to an outside AI service (Anthropic's Claude) to read the lines.", systemImage: "arrow.up.doc")
                Label("Only the invoice is sent. No other data from your phone.", systemImage: "lock")
                Label("A person always checks the result before stock or prices change.", systemImage: "person.fill.checkmark")
            }
            .font(.subheadline)
            Link("Privacy policy", destination: AppInfo.privacyPolicyURL).font(.subheadline.weight(.semibold))
            Spacer()
            Button("Continue", action: accept).buttonStyle(.main)
            Button("Not now") { dismiss() }.frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Theme.app)
        }
        .padding(24)
        .presentationDetents([.large])
    }
}

/// Apple's document camera: finds page edges, flattens, several pages.
struct DocumentScanner: UIViewControllerRepresentable {
    let done: ([UIImage]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let done: ([UIImage]) -> Void
        init(done: @escaping ([UIImage]) -> Void) { self.done = done }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            done((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { done([]) }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { done([]) }
    }
}

/// "Today's invoices" card on the Opening count (SPEC §10.3).
struct InvoicesCard: View {
    @Environment(InvoicesModel.self) private var model
    let date: LocalDate
    let open: () -> Void

    var body: some View {
        let s = InvoicesModel.summary(model.on(date))
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.viewfinder").font(.title2).foregroundStyle(Theme.app)
                    .frame(width: 44, height: 44).background(Theme.appSoft, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today's invoices").font(.headline).foregroundStyle(Theme.ink)
                    Text(subtitle(s)).font(.footnote).foregroundStyle(Theme.muted)
                }
                Spacer()
                if s.ready > 0 {
                    Text("\(s.ready)").font(.subheadline.bold()).foregroundStyle(.white)
                        .frame(minWidth: 26, minHeight: 26).background(Theme.bad, in: Circle())
                        .accessibilityLabel("\(s.ready) ready to check")
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
            }
            .padding(12)
            .card()
        }
        .buttonStyle(.plain)
    }

    private func subtitle(_ s: (ready: Int, reading: Int)) -> String {
        var parts: [String] = []
        if s.ready > 0 { parts.append("\(s.ready) ready to check") }
        if s.reading > 0 { parts.append("\(s.reading) reading…") }
        parts.append("Scan a delivery")
        return parts.joined(separator: " · ")
    }
}
