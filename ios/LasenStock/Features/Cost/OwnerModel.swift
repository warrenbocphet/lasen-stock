import Foundation
import Observation
import FirebaseFirestore
import LasenCore

/// Owner-only data (prices, sales, Square, price changes) and counts over a date range.
/// Only created for an Owner on their own phone: Staff sessions never request this data
/// (and the security rules would refuse it).
@MainActor
@Observable
final class OwnerModel {
    private(set) var prices: [String: Qty] = [:]
    private(set) var priceSources: [String: String] = [:]
    private(set) var priceChanges: [PriceChangeDoc] = []
    private(set) var sales: [LocalDate: SaleDoc] = [:]
    private(set) var menu: [SquareMenuDoc] = []
    private(set) var sold: [SquareSaleDoc] = []
    private(set) var pendingInvoices: [InvoiceDoc] = []
    private(set) var entries: [CountEntry] = []
    private(set) var deliveries: [Delivery] = []
    private(set) var range: ClosedRange<LocalDate>
    private(set) var countsLoaded = false

    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var rangeListeners: [ListenerRegistration] = []
    @ObservationIgnored private let restaurant: DocumentReference

    init(restaurant: DocumentReference, range: ClosedRange<LocalDate>) {
        self.restaurant = restaurant
        self.range = range
    }

    func start() {
        guard listeners.isEmpty else { return }
        listeners.append(restaurant.collection("prices").addSnapshotListener { [weak self] snap, _ in
            var p: [String: Qty] = [:], src: [String: String] = [:]
            for d in snap?.documents ?? [] {
                if let doc = try? d.data(as: PriceDoc.self), let v = doc.pricePerUnit { p[d.documentID] = v; src[d.documentID] = doc.source }
            }
            Task { @MainActor in self?.prices = p; self?.priceSources = src }
        })
        listeners.append(restaurant.collection("priceChanges").order(by: "changedAt", descending: true).limit(to: 300)
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { try? $0.data(as: PriceChangeDoc.self) } ?? []
                Task { @MainActor in self?.priceChanges = v }
            })
        listeners.append(restaurant.collection("squareMenu").addSnapshotListener { [weak self] snap, _ in
            let v = snap?.documents.compactMap { try? $0.data(as: SquareMenuDoc.self) } ?? []
            Task { @MainActor in self?.menu = v.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
        })
        listeners.append(restaurant.collection("invoices").whereField("pricesApplied", isEqualTo: false)
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { try? $0.data(as: InvoiceDoc.self) }.filter { $0.status == .confirmed } ?? []
                Task { @MainActor in self?.pendingInvoices = v }
            })
        loadRange()
    }

    func stop() {
        (listeners + rangeListeners).forEach { $0.remove() }
        listeners = []
        rangeListeners = []
    }

    func setRange(_ r: ClosedRange<LocalDate>) {
        guard r != range else { return }
        range = r
        loadRange()
    }

    private func loadRange() {
        rangeListeners.forEach { $0.remove() }
        rangeListeners = []
        countsLoaded = false
        let from = range.lowerBound, to = range.upperBound
        rangeListeners.append(restaurant.collection("counts")
            .whereField("tradingDate", isGreaterThanOrEqualTo: from.adding(days: -Stock.lookbackDays).iso)
            .whereField("tradingDate", isLessThanOrEqualTo: to.iso)
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { try? $0.data(as: CountDoc.self).entry } ?? []
                Task { @MainActor in self?.entries = v; self?.countsLoaded = true }
            })
        rangeListeners.append(restaurant.collection("deliveries")
            .whereField("tradingDate", isGreaterThanOrEqualTo: from.iso).whereField("tradingDate", isLessThanOrEqualTo: to.iso)
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { d -> Delivery? in
                    guard let doc = try? d.data(as: DeliveryDoc.self), doc.undoneAt == nil else { return nil }
                    return doc.delivery
                } ?? []
                Task { @MainActor in self?.deliveries = v }
            })
        rangeListeners.append(restaurant.collection("sales")
            .whereField(FieldPath.documentID(), isGreaterThanOrEqualTo: from.iso)
            .whereField(FieldPath.documentID(), isLessThanOrEqualTo: to.iso)
            .addSnapshotListener { [weak self] snap, _ in
                var v: [LocalDate: SaleDoc] = [:]
                for d in snap?.documents ?? [] {
                    if let s = try? d.data(as: SaleDoc.self), let date = LocalDate(iso: d.documentID) { v[date] = s }
                }
                Task { @MainActor in self?.sales = v }
            })
        rangeListeners.append(restaurant.collection("squareSales")
            .whereField("tradingDate", isGreaterThanOrEqualTo: from.iso).whereField("tradingDate", isLessThanOrEqualTo: to.iso)
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { try? $0.data(as: SquareSaleDoc.self) } ?? []
                Task { @MainActor in self?.sold = v }
            })
    }

    /// Tests load data directly (the listeners do this in the app).
    func receive(prices: [String: Qty] = [:], entries: [CountEntry] = [], deliveries: [Delivery] = [],
                 sales: [LocalDate: SaleDoc] = [:], menu: [SquareMenuDoc] = [], sold: [SquareSaleDoc] = []) {
        self.prices = prices
        self.entries = entries
        self.deliveries = deliveries
        self.sales = sales
        self.menu = menu
        self.sold = sold
        countsLoaded = true
    }

    // MARK: Derived (pure helpers are in LasenCore)

    var days: [LocalDate] { CostCalculator.days(from: range.lowerBound, through: range.upperBound) }

    func day(_ date: LocalDate) -> DayCounts {
        DayCounts(date: date, entries: entries, deliveries: deliveries.filter { $0.date == date })
    }

    func pricing(_ book: RecipeBook) -> Pricing { Pricing(prices: prices, book: book) }

    func sales(on date: LocalDate) -> Qty? { sales[date]?.netSalesExGst }

    var totalSales: Qty? {
        let v = days.compactMap { sales[$0]?.netSalesExGst }
        return v.isEmpty ? nil : v.reduce(.zero, +)
    }

    /// Menu item id → recipe id.
    var links: [String: String] {
        Dictionary(menu.compactMap { m in m.linkedRecipeId.map { (m.id ?? "", $0) } }, uniquingKeysWith: { a, _ in a })
    }
}
