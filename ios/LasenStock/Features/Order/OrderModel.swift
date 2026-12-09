import Foundation
import Observation
import UserNotifications
import FirebaseFirestore
import LasenCore

struct OrderSend: Hashable {
    let by: String
    let at: Date
}

/// Live Order list data, owned by the tab bar so reminders stay scheduled even if the
/// Order tab is never opened.
@MainActor
@Observable
final class OrderModel {
    private(set) var today: LocalDate
    private(set) var todayBook: CountBook?
    private(set) var baseBook: CountBook?
    private(set) var sends: [String: OrderSend] = [:]

    @ObservationIgnored private let store: RestaurantStore
    @ObservationIgnored private var sendsListener: ListenerRegistration?
    @ObservationIgnored private var sendsDate: LocalDate?
    @ObservationIgnored var calendar: TradingDayCalendar

    init(store: RestaurantStore, calendar: TradingDayCalendar, now: Date = Date()) {
        self.store = store
        self.calendar = calendar
        self.today = calendar.tradingDate(at: now)
    }

    /// Call on appear and when the app comes back to the foreground (the trading day may have changed).
    func refresh(now: Date = Date()) {
        let t = calendar.tradingDate(at: now)
        if t != today || todayBook == nil {
            today = t
            todayBook?.stop()
            let b = CountBook(restaurant: store.ref, date: t)
            b.start()
            b.startSessions()
            todayBook = b
        }
    }

    /// The closing day the list is based on.
    var baseDate: LocalDate {
        OrderBase.date(today: today, daysWithClosings: todayBook?.day.closingDays ?? [])
    }

    /// Loads the base day (if not today) and its "sent" markers. Call when `baseDate` changes.
    func loadBase() {
        let base = baseDate
        if base == today {
            baseBook?.stop()
            baseBook = nil
        } else if baseBook?.date != base {
            baseBook?.stop()
            let b = CountBook(restaurant: store.ref, date: base)
            b.start()
            baseBook = b
        }
        if sendsDate != base {
            sendsListener?.remove()
            sendsDate = base
            sends = [:]
            sendsListener = store.ref.collection("orderSends").whereField("tradingDate", isEqualTo: base.iso)
                .addSnapshotListener { [weak self] snap, _ in
                    var result: [String: OrderSend] = [:]
                    for doc in snap?.documents ?? [] {
                        let d = doc.data()
                        guard let by = d["sentBy"] as? String, let at = (d["sentAt"] as? Timestamp)?.dateValue() else { continue }
                        let key = (d["supplierId"] as? String) ?? "none"
                        result[key] = OrderSend(by: by, at: at)
                    }
                    Task { @MainActor in self?.sends = result }
                }
        }
    }

    var isLoaded: Bool {
        guard let todayBook, todayBook.isLoaded else { return false }
        return baseDate == today || baseBook?.isLoaded == true
    }

    var day: DayCounts {
        if baseDate != today, let baseBook { return baseBook.day }
        return todayBook?.day ?? DayCounts(date: today, entries: [], deliveries: [])
    }

    func groups(query: String = "") -> [SupplierOrder] {
        OrderList.build(items: store.items, suppliers: store.sortedSuppliers, day: day, query: query)
    }

    /// Changes whenever a reminder would change.
    var reminderSignature: String {
        groups().compactMap { g -> String? in
            guard let s = g.supplier, !g.toOrder.isEmpty else { return nil }
            return "\(s.id ?? "")|\(g.toOrder.count)|\(s.cutoff.minutes)|\(s.days)|\(sends[s.id ?? ""] != nil)"
        }.joined(separator: ";")
    }

    func stop() {
        todayBook?.stop()
        baseBook?.stop()
        sendsListener?.remove()
    }
}

/// Local notifications 30 min before each supplier's cut-off when it has items to order (spec §9).
/// Scheduled on the phone, so they work without a server and follow each person's setting.
enum OrderReminders {
    static let prefix = "cutoff-"

    struct Plan: Equatable {
        let id: String
        let title: String
        let body: String
        let fireAt: Date
    }

    /// Pure: which reminders to schedule. Suppliers already sent today are skipped.
    static func plan(groups: [SupplierOrder], sends: [String: OrderSend], now: Date, timeZone: TimeZone) -> [Plan] {
        groups.compactMap { g in
            guard let s = g.supplier, let id = s.id, !g.toOrder.isEmpty, sends[id] == nil,
                  let fire = Cutoff.nextReminder(now: now, timeZone: timeZone, cutoff: s.cutoff, days: s.days) else { return nil }
            let n = g.toOrder.count
            return Plan(id: prefix + id, title: "Order reminder",
                        body: "Order for \(s.name) closes at \(s.cutoff.shortLabel) · \(n) \(n == 1 ? "item" : "items")",
                        fireAt: fire)
        }
    }

    static func schedule(_ plans: [Plan], enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard enabled, await center.notificationSettings().authorizationStatus == .authorized else { return }
        for p in plans {
            let content = UNMutableNotificationContent()
            content.title = p.title
            content.body = p.body
            content.sound = .default
            content.userInfo = ["tab": AppTab.order.rawValue]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, p.fireAt.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: trigger))
        }
    }
}
