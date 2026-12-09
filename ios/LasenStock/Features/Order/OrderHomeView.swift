import SwiftUI
import UserNotifications
import LasenCore

/// Order tab (SPEC §10.4): grouped by supplier, with cut-offs, Copy / Send / Send all.
struct OrderHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(OrderModel.self) private var model
    @State private var query = ""
    @State private var sending: SendTarget?
    @State private var copied: String?
    @State private var showAtPar: Set<String> = []
    @State private var notificationsUndecided = false
    @State private var now = Date()

    private var groups: [SupplierOrder] { model.groups(query: query) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: "Order") {
                        Button("Send all") { sendAll() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.app)
                            .frame(minHeight: 44)
                            .disabled(sendableGroups.isEmpty)
                    }
                    Text("From closing · \(model.baseDate.short)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                    if notificationsUndecided { reminderCard }
                    if !model.isLoaded || !store.isLoaded {
                        SkeletonRows()
                    } else {
                        summaryCard
                        SearchField(text: $query)
                        if groups.allSatisfy({ $0.toOrder.isEmpty }) && query.isEmpty {
                            EmptyStateView(systemImage: "checkmark.seal", title: "Nothing to order",
                                           message: "Everything is at par.")
                        }
                        ForEach(groups) { group in supplierCard(group) }
                    }
                }
                .screenPadding()
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { model.refresh() }
        }
        .sheet(item: $sending) { target in
            SendOrderSheet(target: target, baseDate: model.baseDate) { channel in
                writer.markOrderSent(baseDate: model.baseDate, supplierId: target.group.supplier?.id, channel: channel)
            } next: {
                advanceSendAll(from: target)
            }
        }
        .overlay(alignment: .bottom) {
            if let copied {
                Text(copied)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 100)
                    .transition(.opacity)
            }
        }
        .task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            notificationsUndecided = status == .notDetermined
        }
        .task {
            while !Task.isCancelled {
                now = Date()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    // MARK: Cards

    private var reminderCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "bell.badge").foregroundStyle(Theme.app)
            Text("Get a reminder 30 min before each supplier's order cut-off?")
                .font(.footnote)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
            Button("Turn on") {
                Task {
                    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                    notificationsUndecided = false
                }
            }
            .buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
        }
        .padding(12)
        .card()
    }

    private var summaryCard: some View {
        let s = OrderList.summary(model.groups())
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(Text("\(s.toOrder)").bold()) \(s.toOrder == 1 ? "item" : "items") to order\(s.notCounted > 0 ? " · \(s.notCounted) not counted yet" : "")")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
            Text("Order qty = Par − closing stock. Marked-low items are added too.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card()
    }

    private func supplierCard(_ group: SupplierOrder) -> some View {
        let sent = model.sends[group.id]
        let showOK = showAtPar.contains(group.id) || !query.isEmpty
        let rows = group.rows.filter { showOK || $0.line != .ok }
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(group.name).font(.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    if !group.toOrder.isEmpty {
                        Button(copied == group.name ? "Copied" : "Copy") { copy(group) }
                            .buttonStyle(SmallButtonStyle(background: Theme.appSoft, foreground: Theme.app))
                        Button(sent == nil ? "Send" : "Sent ✓") { sending = SendTarget(group: group, queue: []) }
                            .buttonStyle(SmallButtonStyle(background: sent == nil ? Theme.app : Theme.okSoft,
                                                          foreground: sent == nil ? Theme.onApp : Theme.ok))
                    }
                }
                if let sent {
                    Label("Sent \(TimeOfDayText.time(sent.at)) · \(store.member(sent.by)?.name ?? "Someone")", systemImage: "checkmark.circle")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ok)
                } else if let s = group.supplier {
                    let status = Cutoff.status(now: now, timeZone: model.calendar.timeZone, cutoff: s.cutoff, days: s.days)
                    Label(status.text, systemImage: "clock")
                        .font(.footnote.weight(status.urgent ? .semibold : .regular))
                        .foregroundStyle(status.urgent ? Theme.bad : Theme.muted)
                }
                if let s = group.supplier {
                    Text("Takes orders by \(s.channel.label)").font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .padding(14)

            ForEach(rows) { row in
                Divider().overlay(Theme.line)
                OrderRowView(row: row) { writer.setLow(row.item, false) }
            }
            if !group.atPar.isEmpty && query.isEmpty {
                Divider().overlay(Theme.line)
                Button {
                    if showAtPar.contains(group.id) { showAtPar.remove(group.id) } else { showAtPar.insert(group.id) }
                } label: {
                    Text(showOK ? "Hide items at par" : "\(group.atPar.count) at par")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.app)
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    // MARK: Actions

    private var sendableGroups: [SupplierOrder] { model.groups().filter { !$0.toOrder.isEmpty } }

    private func message(_ group: SupplierOrder) -> String {
        OrderMessage.text(supplier: group.name, restaurant: session.restaurant?.name ?? "LASEN",
                          deliveryDate: model.baseDate.adding(days: 1),
                          lines: OrderList.messageLines(group), sender: session.member?.name ?? "")
    }

    private func copy(_ group: SupplierOrder) {
        UIPasteboard.general.string = message(group)
        withAnimation { copied = group.name }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation { if copied == group.name { copied = nil } }
        }
    }

    private func sendAll() {
        let all = sendableGroups.filter { model.sends[$0.id] == nil }
        guard let first = all.first else { return }
        sending = SendTarget(group: first, queue: Array(all.dropFirst()))
    }

    private func advanceSendAll(from target: SendTarget) {
        guard let next = target.queue.first else { sending = nil; return }
        sending = nil
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            sending = SendTarget(group: next, queue: Array(target.queue.dropFirst()))
        }
    }
}

enum TimeOfDayText {
    /// "3:36 pm" in the restaurant's time zone.
    static func time(_ date: Date, timeZone: TimeZone = TradingDayCalendar.melbourne) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        let comps = c.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(hour: comps.hour ?? 0, minute: comps.minute ?? 0).label
    }
}

struct SendTarget: Identifiable {
    let group: SupplierOrder
    /// Remaining suppliers for Send all.
    let queue: [SupplierOrder]
    var id: String { group.id }
}

/// One row: FOH/BOH tag, name, "On hand 0.25 / Par 1 kg · Used 0.25", and Order / OK / — / Low.
struct OrderRowView: View {
    let row: OrderRow
    let clearLow: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(row.item.section.code)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(Theme.section(row.item.section))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Theme.sectionSoft(row.item.section), in: Capsule())
            VStack(alignment: .leading, spacing: 1) {
                Text(row.item.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(detail).font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
            }
            Spacer(minLength: 4)
            trailing
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let u = row.item.unit
        switch row.line {
        case .low: return "Not counted · marked low"
        default:
            var s = "On hand \(row.closing?.formatted() ?? "–") / Par \(row.item.parQty.formatted()) \(u)"
            if let used = row.used { s += " · Used \(used.formatted())" }
            return s
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch row.line {
        case .order(let q):
            Text("Order \(q.formatted()) \(row.item.unit)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.section(row.item.section))
                .monospacedDigit()
        case .ok:
            Text("OK").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ok)
        case .noCount:
            Text("—").font(.subheadline.weight(.bold)).foregroundStyle(Theme.muted)
                .accessibilityLabel("No closing count yet")
        case .low:
            HStack(spacing: 6) {
                Text("Low").font(.subheadline.weight(.bold)).foregroundStyle(Theme.bad)
                Button("Clear", action: clearLow)
                    .buttonStyle(SmallButtonStyle(background: Theme.fill))
            }
        }
    }
}
