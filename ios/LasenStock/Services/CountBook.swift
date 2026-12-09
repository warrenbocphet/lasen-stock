import Foundation
import Observation
import FirebaseFirestore
import LasenCore

/// Live counts for one trading day, plus the 7 days before (for the opening pre-fill)
/// and the day's deliveries. Screens read `day` (pure `DayCounts`).
@MainActor
@Observable
final class CountBook {
    let date: LocalDate
    private(set) var day: DayCounts
    private(set) var isLoaded = false
    /// "Finish BOH closing" records for the day.
    private(set) var finished: [CountKind: Set<StockSection>] = [:]

    @ObservationIgnored private var entries: [CountEntry] = []
    @ObservationIgnored private var deliveries: [Delivery] = []
    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private let restaurant: DocumentReference

    init(restaurant: DocumentReference, date: LocalDate) {
        self.restaurant = restaurant
        self.date = date
        self.day = DayCounts(date: date, entries: [], deliveries: [])
    }

    func start() {
        guard listeners.isEmpty else { return }
        let from = date.adding(days: -Stock.lookbackDays).iso
        listeners.append(restaurant.collection("counts")
            .whereField("tradingDate", isGreaterThanOrEqualTo: from)
            .whereField("tradingDate", isLessThanOrEqualTo: date.iso)
            .addSnapshotListener { [weak self] snap, _ in
                guard let snap else { return }
                let values = snap.documents.compactMap { try? $0.data(as: CountDoc.self).entry }
                Task { @MainActor in self?.receive(entries: values) }
            })
        listeners.append(restaurant.collection("deliveries")
            .whereField("tradingDate", isEqualTo: date.iso)
            .addSnapshotListener { [weak self] snap, _ in
                guard let snap else { return }
                let values = snap.documents.compactMap { doc -> Delivery? in
                    guard let d = try? doc.data(as: DeliveryDoc.self), d.undoneAt == nil else { return nil }
                    return d.delivery
                }
                Task { @MainActor in self?.receive(deliveries: values) }
            })
    }

    func startSessions() {
        listeners.append(restaurant.collection("countSessions").whereField("tradingDate", isEqualTo: date.iso)
            .addSnapshotListener { [weak self] snap, _ in
                var f: [CountKind: Set<StockSection>] = [:]
                for d in snap?.documents ?? [] {
                    guard let k = (d.data()["kind"] as? String).flatMap(CountKind.init(rawValue:)),
                          let s = (d.data()["section"] as? String).flatMap(StockSection.init(rawValue:)) else { continue }
                    f[k, default: []].insert(s)
                }
                Task { @MainActor in self?.finished = f }
            })
    }

    func stop() {
        listeners.forEach { $0.remove() }
        listeners = []
    }

    // Tests call these directly.
    func receive(entries: [CountEntry]) {
        self.entries = entries
        day = DayCounts(date: date, entries: entries, deliveries: deliveries)
        isLoaded = true
    }

    func receive(deliveries: [Delivery]) {
        self.deliveries = deliveries
        day = DayCounts(date: date, entries: entries, deliveries: deliveries)
    }
}
