import Foundation
import LasenCore

/// One item on the Order list.
struct OrderRow: Identifiable, Hashable {
    let item: Item
    let line: OrderLine
    let closing: Qty?
    let used: Qty?
    var id: String { item.id ?? item.name }
}

/// One supplier card (or "No supplier").
struct SupplierOrder: Identifiable, Hashable {
    let supplier: Supplier?
    let rows: [OrderRow]

    var id: String { supplier?.id ?? "none" }
    var name: String { supplier?.name ?? "No supplier" }
    var toOrder: [OrderRow] { rows.filter { $0.line.needsOrder } }
    var notCounted: [OrderRow] { rows.filter { $0.line == .noCount } }
    var atPar: [OrderRow] { rows.filter { $0.line == .ok } }
}

/// Builds the Order list from items and the base day's counts. Pure, unit-tested.
enum OrderList {
    static func build(items: [Item], suppliers: [Supplier], day: DayCounts, query: String = "") -> [SupplierOrder] {
        var rowsBySupplier: [String: [OrderRow]] = [:]
        let known = Set(suppliers.compactMap(\.id))
        for item in items where item.matches(query) {
            guard let id = item.id else { continue }
            let closing = day.value(id, .closing)
            guard let line = OrderLine.evaluate(par: item.parQty, closing: closing,
                                                isCounted: item.isCounted, isLow: item.isLow) else { continue }
            let key = item.supplierId.flatMap { known.contains($0) ? $0 : nil } ?? "none"
            rowsBySupplier[key, default: []].append(OrderRow(item: item, line: line, closing: closing, used: day.used(id)))
        }
        var groups: [SupplierOrder] = []
        for s in suppliers {
            if let rows = rowsBySupplier[s.id ?? ""] { groups.append(SupplierOrder(supplier: s, rows: sorted(rows))) }
        }
        if let rows = rowsBySupplier["none"] { groups.append(SupplierOrder(supplier: nil, rows: sorted(rows))) }
        return groups
    }

    /// To order first, then no count yet, then at par; by name inside each.
    private static func sorted(_ rows: [OrderRow]) -> [OrderRow] {
        func rank(_ l: OrderLine) -> Int {
            switch l {
            case .order, .low: 0
            case .noCount: 1
            case .ok: 2
            }
        }
        return rows.sorted {
            let (a, b) = (rank($0.line), rank($1.line))
            return a != b ? a < b : $0.item.name.localizedStandardCompare($1.item.name) == .orderedAscending
        }
    }

    /// "12 items to order · 3 not counted yet"
    static func summary(_ groups: [SupplierOrder]) -> (toOrder: Int, notCounted: Int) {
        (groups.reduce(0) { $0 + $1.toOrder.count }, groups.reduce(0) { $0 + $1.notCounted.count })
    }

    static func messageLines(_ group: SupplierOrder) -> [OrderMessageLine] {
        group.toOrder.map { OrderMessageLine(name: $0.item.name, unit: $0.item.unit, line: $0.line) }
    }
}
