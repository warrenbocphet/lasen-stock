import SwiftUI
import PDFKit
import FirebaseFirestore
import LasenCore

/// Live data for one invoice: the invoice, its lines, and (Owner) its prices and price changes.
@MainActor
@Observable
final class InvoiceDetailModel {
    private(set) var invoice: InvoiceDoc?
    private(set) var lines: [InvoiceLineDoc] = []
    private(set) var prices: [InvoicePriceDoc] = []
    private(set) var priceChanges: [(itemId: String, oldPrice: Qty?)] = []
    @ObservationIgnored private var listeners: [ListenerRegistration] = []

    func start(restaurant: DocumentReference, invoiceId: String, owner: Bool) {
        stop()
        listeners.append(restaurant.collection("invoices").document(invoiceId).addSnapshotListener { [weak self] snap, _ in
            let inv = try? snap?.data(as: InvoiceDoc.self)
            Task { @MainActor in self?.invoice = inv }
        })
        listeners.append(restaurant.collection("invoiceLines").whereField("invoiceId", isEqualTo: invoiceId).addSnapshotListener { [weak self] snap, _ in
            let v = (snap?.documents.compactMap { try? $0.data(as: InvoiceLineDoc.self) } ?? []).sorted { $0.index < $1.index }
            Task { @MainActor in self?.lines = v }
        })
        guard owner else { return }
        listeners.append(restaurant.collection("invoicePrices").whereField("invoiceId", isEqualTo: invoiceId).addSnapshotListener { [weak self] snap, _ in
            let v = snap?.documents.compactMap { try? $0.data(as: InvoicePriceDoc.self) } ?? []
            Task { @MainActor in self?.prices = v }
        })
        listeners.append(restaurant.collection("priceChanges").whereField("invoiceId", isEqualTo: invoiceId).addSnapshotListener { [weak self] snap, _ in
            let v = snap?.documents.compactMap { d -> (String, Qty?)? in
                guard let item = d.data()["itemId"] as? String else { return nil }
                return (item, (d.data()["oldPrice"] as? Double).map { Qty(double: $0) })
            } ?? []
            Task { @MainActor in self?.priceChanges = v.map { (itemId: $0.0, oldPrice: $0.1) } }
        })
    }

    func stop() {
        listeners.forEach { $0.remove() }
        listeners = []
    }

    func price(for index: Int) -> InvoicePriceDoc? { prices.first { $0.kind == "line" && $0.index == index } }
    var total: Qty? { prices.first { $0.kind == "total" }?.total }
}

/// Review (SPEC §10.6): pinned pages, one card per line, Confirm / Save invoice only.
struct InvoiceReviewView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    @State var invoiceId: String
    @State private var model = InvoiceDetailModel()
    @State private var matching: InvoiceLineDoc?
    @State private var addingNew: InvoiceLineDoc?
    @State private var confirmUndo = false
    @State private var showDuplicate = false

    private var owner: Bool { session.permissions.canSeeMoney }
    private var threshold: Double { session.restaurant?.priceAlertPct ?? 5 }

    var body: some View {
        Group {
            if let inv = model.invoice {
                content(inv)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Theme.bg)
        .navigationTitle(model.invoice?.title ?? "Invoice")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: invoiceId) { model.start(restaurant: store.ref, invoiceId: invoiceId, owner: owner) }
        .onDisappear { model.stop() }
        .sheet(item: $matching) { line in
            NavigationStack {
                ItemPickerView(title: "Match “\(line.rawText.prefix(30))”") { item in
                    writer.updateLine(line, itemId: item.id, qty: line.qtyInItemUnit ?? line.qtyOnInvoice, resolution: .matched)
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { matching = nil } } }
            }
        }
        .sheet(item: $addingNew) { line in AddItemFromInvoiceView(line: line) }
        .onChange(of: model.invoice?.duplicateOf) { _, dup in
            showDuplicate = dup != nil && model.invoice?.duplicateDismissed != true && model.invoice?.status == .ready
        }
        .alert("This invoice looks already scanned", isPresented: $showDuplicate) {
            Button("Open it") { if let d = model.invoice?.duplicateOf { invoiceId = d } }
            Button("Scan anyway") { if let inv = model.invoice { writer.dismissDuplicate(inv) } }
        } message: {
            Text(duplicateText)
        }
    }

    private var duplicateText: String {
        guard let inv = model.invoice else { return "" }
        var s = [inv.supplierName, inv.invoiceNumber.map { "#\($0)" }, inv.invoiceDate].compactMap { $0 }.joined(separator: " · ")
        if owner, let t = model.total { s += " · \(t.money())" }
        return s
    }

    @ViewBuilder
    private func content(_ inv: InvoiceDoc) -> some View {
        switch inv.status {
        case .uploading, .queued, .reading:
            VStack(spacing: 14) {
                ProgressView()
                Text(inv.status == .uploading ? "Waiting to send…" : "Claude is reading this invoice…").font(.headline)
                Text("You can leave this screen. You'll get a notification when it's ready to check.")
                    .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
            .padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            EmptyStateView(systemImage: "exclamationmark.triangle", title: "Couldn't read",
                           message: inv.failureReason ?? "Try a clearer, flatter photo.",
                           buttonTitle: "Scan again") { dismiss() }
        case .ready:
            review(inv)
        case .confirmed, .savedOnly, .undone:
            confirmedView(inv)
        }
    }

    // MARK: Review

    private func review(_ inv: InvoiceDoc) -> some View {
        let reviewLines = model.lines.map(\.review)
        let priceUpdates = owner ? model.lines.filter { l in
            l.review.delivers && model.price(for: l.index).map { $0.unitPrice != nil && $0.unitPrice != $0.currentPrice } == true
        }.count : nil
        return VStack(spacing: 0) {
            InvoicePagesView(paths: inv.pagePaths ?? [], isPDF: inv.isPDF == true).frame(height: 210)
            ScrollView {
                VStack(spacing: 10) {
                    Text([inv.invoiceNumber.map { "#\($0)" }, inv.deliveryTradingDate.short, inv.pageCount.map { "\($0) \($0 == 1 ? "page" : "pages")" }]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(Theme.muted)
                    ForEach(model.lines) { line in lineCard(line) }
                }
                .screenPadding()
                .padding(.vertical, 12)
            }
            VStack(spacing: 8) {
                Text(InvoiceReview.hint(reviewLines, deliveryDate: inv.deliveryTradingDate, priceUpdates: priceUpdates))
                    .font(.footnote)
                    .foregroundStyle(InvoiceReview.linesNeedingChoice(reviewLines) > 0 ? Theme.bad : Theme.muted)
                    .multilineTextAlignment(.center)
                Button(InvoiceReview.confirmTitle(reviewLines)) {
                    writer.confirmInvoice(inv, lines: model.lines, prices: model.prices, items: store.items, applyPrices: owner)
                }
                .buttonStyle(.main)
                .disabled(!InvoiceReview.canConfirm(reviewLines))
                Button("Save invoice only") { writer.saveInvoiceOnly(inv) }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.app).frame(minHeight: 40)
            }
            .padding(.horizontal, Theme.margin).padding(.top, 10)
            .background(.regularMaterial)
        }
    }

    private func lineCard(_ line: InvoiceLineDoc) -> some View {
        let item = store.item(line.matchedItemId)
        return VStack(alignment: .leading, spacing: 8) {
            Text(line.rawText).font(.system(.footnote, design: .monospaced)).foregroundStyle(Theme.ink)
            if line.lineType != .product {
                Text("\(line.lineType.rawValue.capitalized) · no item needed").font(.footnote).foregroundStyle(Theme.muted)
            } else if line.resolution == .ignored {
                HStack {
                    Text("Ignored").font(.subheadline).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Undo") { writer.updateLine(line, itemId: nil, qty: line.qtyInItemUnit, resolution: .pending) }
                        .buttonStyle(SmallButtonStyle(background: Theme.fill))
                }
            } else {
                Button { matching = line } label: {
                    HStack {
                        Text(item?.name ?? "— not matched —")
                            .font(.headline)
                            .foregroundStyle(item == nil ? Theme.bad : Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Theme.muted)
                    }
                    .padding(10)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                if let item {
                    QtyField(line: line, unit: item.unit)
                    if let pack = line.packName, let n = line.qtyOnInvoice, let size = item.packSizes.first(where: { $0.name.caseInsensitiveCompare(pack) == .orderedSame })?.size {
                        Text("\(n.formatted()) \(pack) × \(size.formatted()) \(item.unit) = \((n * size).formatted()) \(item.unit)")
                            .font(.footnote).foregroundStyle(Theme.section(item.section))
                    }
                }
                if let note = line.checkNote {
                    Label("Check · \(note)", systemImage: "exclamationmark.circle")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.bad)
                }
                if owner, let p = model.price(for: line.index), let unitPrice = p.unitPrice, let item {
                    let alert = PriceText.isAlert(pct: p.changePct, threshold: threshold)
                    Text(PriceText.change(current: p.currentPrice, new: unitPrice, unit: item.unit, pct: p.changePct))
                        .font(.footnote.weight(alert ? .bold : .regular))
                        .foregroundStyle(alert ? Theme.bad : Theme.muted)
                    if let n = p.note { Text(n).font(.caption).foregroundStyle(Theme.muted) }
                }
                if item == nil {
                    HStack(spacing: 8) {
                        Button("Match…") { matching = line }.buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
                        Button("Add as new") { addingNew = line }.buttonStyle(SmallButtonStyle(background: Theme.appSoft, foreground: Theme.app))
                        Button("Ignore") { writer.updateLine(line, itemId: nil, qty: line.qtyInItemUnit, resolution: .ignored) }
                            .buttonStyle(SmallButtonStyle(background: Theme.fill))
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    // MARK: Confirmed

    private func confirmedView(_ inv: InvoiceDoc) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                InvoicePagesView(paths: inv.pagePaths ?? [], isPDF: inv.isPDF == true).frame(height: 240).card()
                Group {
                    switch inv.status {
                    case .confirmed:
                        Label("Confirmed by \(store.member(inv.confirmedBy)?.name ?? "someone") · \(inv.confirmedAt.map { TimeOfDayText.time($0) } ?? "") · added to \(inv.deliveryTradingDate.short) opening", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Theme.ok)
                    case .undone:
                        Label("Undone by \(store.member(inv.undoneBy)?.name ?? "someone"). Quantities and prices were put back.", systemImage: "arrow.uturn.backward.circle")
                            .foregroundStyle(Theme.muted)
                    default:
                        Label("Saved only. Stock and prices were not changed.", systemImage: "tray").foregroundStyle(Theme.muted)
                    }
                }
                .font(.subheadline.weight(.semibold))
                if owner, inv.status == .confirmed, inv.pricesApplied == false {
                    MessageBox(notice: Notice(text: "Confirmed by staff. Price changes wait for you in Cost › Price updates.", tone: .neutral))
                }
                let delivered = model.lines.filter(\.review.delivers)
                ForEach(StockSection.allCases) { section in
                    let rows = delivered.filter { store.item($0.matchedItemId)?.section == section }
                    if !rows.isEmpty {
                        let byCat = Dictionary(grouping: rows) { store.item($0.matchedItemId)?.categoryId ?? "" }
                        ForEach(store.categories(in: section).filter { byCat[$0.id ?? ""] != nil }) { cat in
                            VStack(alignment: .leading, spacing: 0) {
                                CategoryHeader(name: "\(section.code) › \(cat.name)", section: section)
                                VStack(spacing: 0) {
                                    ForEach(byCat[cat.id ?? ""]!) { l in
                                        let it = store.item(l.matchedItemId)
                                        HStack {
                                            Text(it?.name ?? "")
                                            Spacer()
                                            Text("+\(l.qtyInItemUnit?.formatted() ?? "") \(it?.unit ?? "")").monospacedDigit().foregroundStyle(Theme.ok)
                                        }
                                        .font(.subheadline).padding(.horizontal, 14).padding(.vertical, 9)
                                    }
                                }
                                .card()
                            }
                        }
                    }
                }
                if session.permissions.canUndoInvoice && inv.status == .confirmed {
                    Button("Undo this invoice", role: .destructive) { confirmUndo = true }
                        .buttonStyle(.mainSecondary)
                        // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                        .confirmationDialog("Undo this invoice?", isPresented: $confirmUndo, titleVisibility: .visible) {
                            Button("Undo this invoice", role: .destructive) {
                                writer.undoInvoice(inv, lines: model.lines, priceChanges: model.priceChanges)
                            }
                        } message: {
                            Text(undoText(inv))
                        }
                }
            }
            .screenPadding()
            .padding(.vertical, 12)
        }
    }

    private func undoText(_ inv: InvoiceDoc) -> String {
        let n = model.lines.filter(\.review.delivers).count
        var s = "This takes \(n) \(n == 1 ? "item" : "items") back out of \(inv.deliveryTradingDate.short) opening stock"
        let restore = model.priceChanges.compactMap { c -> String? in
            guard let name = store.item(c.itemId)?.name else { return nil }
            return "\(name) \(c.oldPrice?.money() ?? "no price")"
        }
        if !restore.isEmpty { s += " and puts back the old prices (\(restore.joined(separator: ", ")))" }
        return s + "."
    }
}

/// Editable quantity in the item's unit.
private struct QtyField: View {
    @Environment(StockWriter.self) private var writer
    let line: InvoiceLineDoc
    let unit: String
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Text("Received").font(.subheadline)
            Spacer()
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.headline.monospacedDigit())
                .frame(width: 90)
                .focused($focused)
                .onSubmit(save)
                .onChange(of: focused) { _, f in if !f { save() } }
            Text(unit).foregroundStyle(Theme.muted)
        }
        .onAppear { text = QtyInput.text(line.qtyInItemUnit) }
        .onChange(of: line.qtyInItemUnit) { _, q in if !focused { text = QtyInput.text(q) } }
    }

    private func save() {
        let q = QtyInput.parse(text)
        guard q != line.qtyInItemUnit else { return }
        writer.updateLine(line, itemId: line.matchedItemId, qty: q, resolution: .matched)
    }
}

/// Pinned, swipeable, pinch-to-zoom invoice pages (photos or a PDF).
struct InvoicePagesView: View {
    let paths: [String]
    let isPDF: Bool
    @State private var page = 0

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isPDF, let path = paths.first {
                RemotePDFView(path: path)
            } else if paths.isEmpty {
                Image(systemName: "doc").font(.largeTitle).foregroundStyle(Theme.muted).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TabView(selection: $page) {
                    ForEach(Array(paths.enumerated()), id: \.offset) { i, p in
                        ZoomablePage(path: p).tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                if paths.count > 1 {
                    Text("\(page + 1) / \(paths.count)").font(.caption.bold()).padding(6)
                        .background(.regularMaterial, in: Capsule()).padding(8)
                }
            }
        }
        .background(Theme.fill)
        .clipped()
    }
}

private struct ZoomablePage: View {
    let path: String
    @State private var url: URL?
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
                    .scaleEffect(scale * pinch)
                    .gesture(MagnifyGesture()
                        .updating($pinch) { v, s, _ in s = v.magnification }
                        .onEnded { v in scale = min(4, max(1, scale * v.magnification)) })
                    .onTapGesture(count: 2) { withAnimation { scale = scale > 1 ? 1 : 2.5 } }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { url = await PhotoURLCache.shared.url(for: path) }
        .accessibilityLabel("Invoice page")
    }
}

private struct RemotePDFView: UIViewRepresentable {
    let path: String

    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        Task { @MainActor in
            if let url = await PhotoURLCache.shared.url(for: path),
               let (data, _) = try? await URLSession.shared.data(from: url) {
                v.document = PDFDocument(data: data)
            }
        }
        return v
    }

    func updateUIView(_ v: PDFView, context: Context) {}
}

/// "Add as new" from an invoice line: creates the item (NEW badge) and matches the line.
struct AddItemFromInvoiceView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let line: InvoiceLineDoc
    @State private var section: StockSection = .boh
    @State private var draft = ItemDraft()
    @State private var qtyText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(line.rawText).font(.system(.footnote, design: .monospaced))
                }
                Section {
                    Picker("Section", selection: $section) {
                        ForEach(StockSection.allCases) { Text($0.code).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Name", text: $draft.name)
                    Picker("Unit", selection: $draft.unit) { ForEach(Units.common, id: \.self) { Text($0).tag($0) } }
                    Picker("Category", selection: $draft.categoryId) {
                        Text("Choose…").tag(String?.none)
                        ForEach(store.categories(in: section)) { Text($0.name).tag($0.id) }
                    }
                    HStack {
                        Text("Received")
                        Spacer()
                        TextField("0", text: $qtyText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                        Text(draft.unit).foregroundStyle(Theme.muted)
                    }
                } footer: {
                    Text("It gets a NEW badge until the Owner adds par, supplier and price.")
                }
            }
            .navigationTitle("Add as new item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let order = Reorder.nextSortOrder(after: store.items(inCategory: draft.categoryId).map(\.sortOrder))
                        let id = writer.createItem(draft, section: section, sortOrder: order, isNew: true)
                        writer.updateLine(line, itemId: id, qty: QtyInput.parse(qtyText), resolution: .matched)
                        dismiss()
                    }
                    .disabled(!draft.problems(otherNames: store.otherItemNames(in: section, excluding: nil)).isEmpty)
                }
            }
            .onAppear {
                draft.name = line.rawText.split(separator: " ").prefix(4).joined(separator: " ").capitalized
                qtyText = QtyInput.text(line.qtyInItemUnit ?? line.qtyOnInvoice)
            }
        }
    }
}
