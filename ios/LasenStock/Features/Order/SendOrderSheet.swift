import SwiftUI
import MessageUI
import LasenCore

/// Send sheet (SPEC §10.4): message preview, open the supplier's channel, other ways, mark as sent.
struct SendOrderSheet: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let target: SendTarget
    let baseDate: LocalDate
    let markSent: (String) -> Void
    let next: () -> Void

    @State private var composer: Composer?
    @State private var didOpen = false

    enum Composer: String, Identifiable { case sms, email; var id: String { rawValue } }

    private var group: SupplierOrder { target.group }
    private var supplier: Supplier? { group.supplier }
    private var contact: String { supplier?.contact?.trimmingCharacters(in: .whitespaces) ?? "" }

    private var message: String {
        OrderMessage.text(supplier: group.name, restaurant: session.restaurant?.name ?? "LASEN",
                          deliveryDate: baseDate.adding(days: 1), lines: OrderList.messageLines(group),
                          sender: session.member?.name ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(message)
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(Theme.ink)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .card()

                    if let channel = supplier?.channel {
                        Button(primaryTitle(channel)) { open(channel) }
                            .buttonStyle(.main)
                    }
                    otherWays
                    if didOpen || supplier == nil {
                        Button("Mark as sent") { finish(channel: supplier?.channel.rawValue ?? "other") }
                            .buttonStyle(.mainSecondary)
                    }
                    if contact.isEmpty, supplier != nil {
                        Text("No contact saved for \(group.name). Add one in Kitchen › Items › Suppliers.")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(Theme.margin)
            }
            .background(Theme.bg)
            .navigationTitle(target.queue.isEmpty ? "Send to \(group.name)" : "Send all · next: \(target.queue[0].name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if !target.queue.isEmpty {
                    ToolbarItem(placement: .confirmationAction) { Button("Skip") { next() } }
                }
            }
            .sheet(item: $composer) { kind in
                switch kind {
                case .sms:
                    MessageComposer(recipients: contact.isEmpty ? [] : [contact], body: message) { sent in
                        composer = nil
                        if sent { finish(channel: "sms") }
                    }
                case .email:
                    MailComposer(recipients: contact.isEmpty ? [] : [contact],
                                 subject: "Order for \(session.restaurant?.name ?? "LASEN"), \(baseDate.adding(days: 1).short)",
                                 body: message) { sent in
                        composer = nil
                        if sent { finish(channel: "email") }
                    }
                }
            }
        }
    }

    private var otherWays: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Other ways").font(.footnote.weight(.semibold)).textCase(.uppercase).foregroundStyle(Theme.muted)
                .padding(.bottom, 6)
            VStack(spacing: 0) {
                ForEach(OrderChannel.allCases.filter { $0 != supplier?.channel }) { c in
                    Button { open(c) } label: { row(primaryTitle(c), icon: icon(c)) }
                        .buttonStyle(.plain)
                    Divider().overlay(Theme.line)
                }
                ShareLink(item: message) { row("More… (Share)", icon: "square.and.arrow.up") }
                    .simultaneousGesture(TapGesture().onEnded { didOpen = true })
            }
            .card()
        }
    }

    private func row(_ title: String, icon: String) -> some View {
        HStack {
            Image(systemName: icon).frame(width: 24).foregroundStyle(Theme.app)
            Text(title).foregroundStyle(Theme.ink)
            Spacer()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private func primaryTitle(_ c: OrderChannel) -> String {
        switch c {
        case .sms: "Open SMS"
        case .whatsapp: "Open WhatsApp"
        case .email: "Open Email"
        case .phone: contact.isEmpty ? "Call" : "Call \(contact)"
        }
    }

    private func icon(_ c: OrderChannel) -> String {
        switch c {
        case .sms: "message"
        case .whatsapp: "bubble.left.and.text.bubble.right"
        case .email: "envelope"
        case .phone: "phone"
        }
    }

    private func open(_ c: OrderChannel) {
        let text = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        switch c {
        case .sms:
            if MFMessageComposeViewController.canSendText() {
                composer = .sms
            } else if let url = URL(string: "sms:\(contact.filter { $0.isNumber || $0 == "+" })&body=\(text)") {
                openURL(url)
                didOpen = true
            }
        case .email:
            if MFMailComposeViewController.canSendMail() {
                composer = .email
            } else if let url = URL(string: "mailto:\(contact)?body=\(text)") {
                openURL(url)
                didOpen = true
            }
        case .whatsapp:
            let phone = Phone.international(contact).map { "phone=\($0)&" } ?? ""
            if let url = URL(string: "whatsapp://send?\(phone)text=\(text)") {
                UIPasteboard.general.string = message
                openURL(url)
                didOpen = true
            }
        case .phone:
            // Read the order out: copy it so it's handy, then call.
            UIPasteboard.general.string = message
            if let url = URL(string: "tel:\(contact.filter { $0.isNumber || $0 == "+" })") { openURL(url) }
            didOpen = true
        }
    }

    private func finish(channel: String) {
        markSent(channel)
        if target.queue.isEmpty { dismiss() } else { next() }
    }
}

/// System SMS composer. Reports whether the message was sent.
struct MessageComposer: UIViewControllerRepresentable {
    let recipients: [String]
    let body: String
    let done: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = recipients
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let done: (Bool) -> Void
        init(done: @escaping (Bool) -> Void) { self.done = done }
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            done(result == .sent)
        }
    }
}

/// System email composer. Reports whether the email was sent.
struct MailComposer: UIViewControllerRepresentable {
    let recipients: [String]
    let subject: String
    let body: String
    let done: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.setToRecipients(recipients)
        vc.setSubject(subject)
        vc.setMessageBody(body, isHTML: false)
        vc.mailComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let done: (Bool) -> Void
        init(done: @escaping (Bool) -> Void) { self.done = done }
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            done(result == .sent)
        }
    }
}
