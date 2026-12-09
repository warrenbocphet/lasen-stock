import Foundation
import Observation
import FirebaseFirestore
import LasenCore

/// Prep tasks for one trading day.
@MainActor
@Observable
final class PrepBook {
    let date: LocalDate
    private(set) var tasks: [PrepTaskDoc] = []
    private(set) var isLoaded = false
    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private let restaurant: DocumentReference

    init(restaurant: DocumentReference, date: LocalDate) {
        self.restaurant = restaurant
        self.date = date
    }

    func start() {
        guard listener == nil else { return }
        listener = restaurant.collection("prepTasks").whereField("tradingDate", isEqualTo: date.iso)
            .addSnapshotListener { [weak self] snap, _ in
                guard let snap else { return }
                let v = snap.documents.compactMap { try? $0.data(as: PrepTaskDoc.self) }
                Task { @MainActor in self?.receive(v) }
            }
    }

    func stop() { listener?.remove(); listener = nil }

    func receive(_ tasks: [PrepTaskDoc]) {
        self.tasks = tasks
        isLoaded = true
    }

    func tasks(in section: StockSection) -> [PrepTaskDoc] { tasks.filter { $0.section == section } }

    /// Planned batches per recipe (for the plan screen).
    func plan(in section: StockSection) -> [String: Qty] {
        var p: [String: Qty] = [:]
        for t in tasks(in: section) { if let r = t.recipeId, let b = t.batches { p[r] = b } }
        return p
    }
}

/// Today's and tomorrow's prep, owned by the tab bar (Opening banner, Owner day status).
@MainActor
@Observable
final class PrepModel {
    private(set) var today: LocalDate
    private(set) var todayBook: PrepBook?
    private(set) var tomorrowBook: PrepBook?
    @ObservationIgnored private let store: RestaurantStore
    @ObservationIgnored var calendar: TradingDayCalendar

    init(store: RestaurantStore, calendar: TradingDayCalendar, now: Date = Date()) {
        self.store = store
        self.calendar = calendar
        self.today = calendar.tradingDate(at: now)
    }

    func refresh(now: Date = Date()) {
        let t = calendar.tradingDate(at: now)
        guard t != today || todayBook == nil else { return }
        today = t
        todayBook?.stop(); tomorrowBook?.stop()
        let a = PrepBook(restaurant: store.ref, date: t), b = PrepBook(restaurant: store.ref, date: t.adding(days: 1))
        a.start(); b.start()
        todayBook = a
        tomorrowBook = b
    }

    func stop() { todayBook?.stop(); tomorrowBook?.stop() }

    /// Tasks still to do today in a section ("3 prep tasks waiting").
    func waiting(in section: StockSection) -> Int {
        todayBook?.tasks(in: section).filter { $0.state == .todo }.count ?? 0
    }
}

/// Orders tasks for display: sub-recipes before the dishes that use them, custom tasks after,
/// done and skipped at the bottom (spec §6.8, §10.5). Pure, unit-tested.
enum PrepOrdering {
    static func sorted(_ tasks: [PrepTaskDoc], book: RecipeBook) -> [PrepTaskDoc] {
        let recipeOrder = book.prepOrder(tasks.compactMap(\.recipeId))
        func rank(_ t: PrepTaskDoc) -> (Int, Int, Int, String) {
            let finished = t.state == .todo ? 0 : 1
            let kind = t.recipeId == nil ? 1 : 0
            let pos = t.recipeId.flatMap { recipeOrder.firstIndex(of: $0) } ?? (t.sortOrder ?? 0)
            return (finished, kind, pos, t.title ?? t.customText ?? "")
        }
        return tasks.sorted { rank($0) < rank($1) }
    }

    /// "Done 3 / 7" counts done and skipped as finished.
    static func progress(_ tasks: [PrepTaskDoc]) -> (done: Int, total: Int) {
        (tasks.filter { $0.state != .todo }.count, tasks.count)
    }
}
