import Foundation

// Food cost (spec §6.9) and Expected vs actual (spec §6.10). Owner only.

/// What the cost rules need to know about an item.
public struct CostItem: Hashable, Sendable {
    public var id: String
    public var section: StockSection
    public var isPackaging: Bool
    public var isCounted: Bool

    public init(id: String, section: StockSection, isPackaging: Bool, isCounted: Bool = true) {
        self.id = id
        self.section = section
        self.isPackaging = isPackaging
        self.isCounted = isCounted
    }
}

public enum CostBucket: String, CaseIterable, Sendable {
    case kitchen, bar, packaging

    public var label: String {
        switch self {
        case .kitchen: "Kitchen (BOH)"
        case .bar: "Bar/FOH"
        case .packaging: "Packaging"
        }
    }
}

public enum PriceSource: Hashable, Sendable {
    case entered
    case recipe
}

public struct Pricing: Sendable {
    public let prices: [String: Qty]
    public let book: RecipeBook

    public init(prices: [String: Qty], book: RecipeBook) {
        self.prices = prices
        self.book = book
    }

    /// Price per item unit: the entered price, else the recipe's cost ÷ yield (recursive, spec §6.9).
    public func unitCost(_ itemId: String) -> (price: Qty, source: PriceSource)? {
        var visiting = Set<String>()
        return unitCost(itemId, &visiting)
    }

    private func unitCost(_ itemId: String, _ visiting: inout Set<String>) -> (price: Qty, source: PriceSource)? {
        if let p = prices[itemId] { return (p, .entered) }
        guard let r = book.producer(of: itemId), let y = r.yieldQty, y > .zero, !visiting.contains(itemId) else { return nil }
        visiting.insert(itemId)
        defer { visiting.remove(itemId) }
        var total = Qty.zero
        for ing in r.ingredients {
            guard let c = unitCost(ing.itemId, &visiting) else { return nil }   // one unknown price → unknown
            total = total + c.price * ing.qty
        }
        return (total / y, .recipe)
    }
}

public struct UsageLine: Hashable, Sendable {
    public var itemId: String
    public var used: Qty
    public var unitPrice: Qty
    public var value: Qty
    public var bucket: CostBucket
}

public struct DayCost: Sendable {
    public var date: LocalDate
    public var lines: [UsageLine]
    public var byBucket: [CostBucket: Qty]
    /// Items used with no price at all.
    public var noPrice: [String]
    /// Stock went up (check invoices).
    public var negativeUsage: [String]
    /// Priced, counted items with no closing (or opening) that day.
    public var notCounted: [String]

    /// Food and drink, without packaging (the headline number).
    public var foodCost: Qty { (byBucket[.kitchen] ?? .zero) + (byBucket[.bar] ?? .zero) }
    public var totalInclPackaging: Qty { foodCost + (byBucket[.packaging] ?? .zero) }
}

public enum CostCalculator {
    public static func bucket(_ item: CostItem) -> CostBucket {
        if item.isPackaging { return .packaging }
        return item.section == .boh ? .kitchen : .bar
    }

    /// Usage × price for one day: usage = opening (incl. deliveries) − closing.
    public static func day(_ day: DayCounts, items: [CostItem], pricing: Pricing) -> DayCost {
        var lines: [UsageLine] = []
        var byBucket: [CostBucket: Qty] = [:]
        var noPrice: [String] = [], negative: [String] = [], notCounted: [String] = []
        for item in items where item.isCounted {
            guard let used = day.used(item.id) else {
                if pricing.unitCost(item.id) != nil { notCounted.append(item.id) }
                continue
            }
            if used < .zero { negative.append(item.id) }
            guard let price = pricing.unitCost(item.id)?.price else {
                if !used.isZero { noPrice.append(item.id) }
                continue
            }
            let value = used * price
            let b = bucket(item)
            lines.append(UsageLine(itemId: item.id, used: used, unitPrice: price, value: value, bucket: b))
            byBucket[b] = (byBucket[b] ?? .zero) + value
        }
        lines.sort { $0.value > $1.value }
        return DayCost(date: day.date, lines: lines, byBucket: byBucket, noPrice: noPrice, negativeUsage: negative, notCounted: notCounted)
    }

    /// % of sales, one decimal. Nil without sales.
    public static func percent(_ cost: Qty, of sales: Qty?) -> Double? {
        guard let sales, sales > .zero else { return nil }
        return (cost / sales * 1000).doubleValue.rounded() / 10
    }

    /// Adds days together (week to date).
    public static func sum(_ days: [DayCost]) -> (byBucket: [CostBucket: Qty], lines: [UsageLine]) {
        var byBucket: [CostBucket: Qty] = [:]
        var byItem: [String: UsageLine] = [:]
        for d in days {
            for (b, v) in d.byBucket { byBucket[b] = (byBucket[b] ?? .zero) + v }
            for l in d.lines {
                if var e = byItem[l.itemId] {
                    e.used = e.used + l.used
                    e.value = e.value + l.value
                    byItem[l.itemId] = e
                } else {
                    byItem[l.itemId] = l
                }
            }
        }
        return (byBucket, byItem.values.sorted { $0.value > $1.value })
    }

    /// Monday of the week containing `date` (weeks run Monday–Sunday).
    public static func weekStart(_ date: LocalDate) -> LocalDate {
        let back = (date.weekday + 5) % 7      // Mon → 0, Tue → 1 … Sun → 6
        return date.adding(days: -back)
    }

    public static func days(from: LocalDate, through: LocalDate) -> [LocalDate] {
        guard from <= through else { return [] }
        return (0...from.days(until: through)).map { from.adding(days: $0) }
    }
}

// MARK: - Expected vs actual (spec §6.10)

public struct SoldItem: Hashable, Sendable {
    /// Square catalog id (item variation or modifier).
    public var menuItemId: String
    public var qty: Qty

    public init(menuItemId: String, qty: Qty) {
        self.menuItemId = menuItemId
        self.qty = qty
    }
}

public struct ExpectedVsActual: Hashable, Sendable {
    public var itemId: String
    public var expected: Qty
    public var actual: Qty?
    /// actual − expected.
    public var difference: Qty?
    public var differenceValue: Qty?
}

public enum ExpectedUsage {
    /// Raw ingredients used by what was sold: each sold unit is one serve of its linked dish recipe
    /// (batches = qty ÷ yield, or qty if the recipe has no yield), expanded through sub-recipes.
    public static func expected(sold: [SoldItem], links: [String: String], book: RecipeBook) -> [String: Qty] {
        var out: [String: Qty] = [:]
        for s in sold {
            guard let rid = links[s.menuItemId], let r = book.recipe(rid) else { continue }
            let batches = (r.yieldQty ?? .zero) > .zero ? s.qty / r.yieldQty! : s.qty
            var visiting = Set<String>()
            expand(rid, batches: batches, book: book, into: &out, visiting: &visiting)
        }
        return out
    }

    private static func expand(_ rid: String, batches: Qty, book: RecipeBook, into out: inout [String: Qty], visiting: inout Set<String>) {
        guard let r = book.recipe(rid), !visiting.contains(rid) else { return }
        visiting.insert(rid)
        defer { visiting.remove(rid) }
        for ing in r.ingredients {
            let need = ing.qty * batches
            if let sub = book.producer(of: ing.itemId), let y = sub.yieldQty, y > .zero, !visiting.contains(sub.id) {
                expand(sub.id, batches: need / y, book: book, into: &out, visiting: &visiting)
            } else {
                out[ing.itemId] = (out[ing.itemId] ?? .zero) + need
            }
        }
    }

    /// Rows sorted by the dollar difference (largest first).
    public static func compare(expected: [String: Qty], actual: [String: Qty], pricing: Pricing) -> [ExpectedVsActual] {
        Set(expected.keys).union(actual.keys).map { id in
            let e = expected[id] ?? .zero
            let a = actual[id]
            let diff = a.map { $0 - e }
            let value = diff.flatMap { d in pricing.unitCost(id).map { d * $0.price } }
            return ExpectedVsActual(itemId: id, expected: e, actual: a, difference: diff, differenceValue: value)
        }
        .sorted {
            let a = $0.differenceValue.map { Swift.abs($0.doubleValue) } ?? -1
            let b = $1.differenceValue.map { Swift.abs($0.doubleValue) } ?? -1
            return a != b ? a > b : $0.itemId < $1.itemId
        }
    }
}

// MARK: - What went up

public struct PriceChangeRecord: Hashable, Sendable {
    public var itemId: String
    public var oldPrice: Qty?
    public var newPrice: Qty
    public var supplierName: String?
    public var at: Date

    public init(itemId: String, oldPrice: Qty?, newPrice: Qty, supplierName: String?, at: Date) {
        self.itemId = itemId
        self.oldPrice = oldPrice
        self.newPrice = newPrice
        self.supplierName = supplierName
        self.at = at
    }
}

public struct PriceRise: Hashable, Sendable {
    public var itemId: String
    public var supplierName: String?
    public var pct: Double
    /// (new − old) × quantity used in the period.
    public var addedCost: Qty
}

public enum WhatWentUp {
    /// Price rises in the period, sorted by how many dollars they added (spec §10.9).
    /// When an item changed twice, the latest change counts.
    public static func rises(_ changes: [PriceChangeRecord], used: [String: Qty]) -> [PriceRise] {
        var latest: [String: PriceChangeRecord] = [:]
        for c in changes.sorted(by: { $0.at < $1.at }) { latest[c.itemId] = c }
        return latest.values.compactMap { c in
            guard let old = c.oldPrice, old > .zero, c.newPrice > old else { return nil }
            let pct = ((c.newPrice - old) / old * 1000).doubleValue.rounded() / 10
            return PriceRise(itemId: c.itemId, supplierName: c.supplierName, pct: pct,
                             addedCost: (c.newPrice - old) * (used[c.itemId] ?? .zero).clampedAtZero())
        }
        .sorted { $0.addedCost != $1.addedCost ? $0.addedCost > $1.addedCost : $0.pct > $1.pct }
    }
}

// MARK: - Owner day status (spec §10 "Owner day status line")

public enum DayStatus {
    /// A count kind is done when every section that has counted items finished it.
    public static func done(finished: Set<StockSection>, sectionsWithItems: Set<StockSection>) -> Bool {
        !sectionsWithItems.isEmpty && sectionsWithItems.isSubset(of: finished)
    }

    public struct Part: Hashable, Sendable {
        public enum Target: Hashable, Sendable { case opening, closing, invoices, prep, issues }
        public var text: String
        public var good: Bool?
        public var target: Target
    }

    /// "Today: Opening ✓ · Closing ✗ · Invoices 2 · Prep 5/7 · Issues 1"
    public static func parts(openingDone: Bool, closingDone: Bool, invoices: Int, prepDone: Int, prepTotal: Int, issues: Int) -> [Part] {
        var p = [
            Part(text: "Opening \(openingDone ? "✓" : "✗")", good: openingDone, target: .opening),
            Part(text: "Closing \(closingDone ? "✓" : "✗")", good: closingDone, target: .closing),
            Part(text: "Invoices \(invoices)", good: nil, target: .invoices),
        ]
        if prepTotal > 0 { p.append(Part(text: "Prep \(prepDone)/\(prepTotal)", good: nil, target: .prep)) }
        if issues > 0 { p.append(Part(text: "Issues \(issues)", good: false, target: .issues)) }
        return p
    }
}
