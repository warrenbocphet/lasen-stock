import Foundation

// Opening and Closing counts (spec §6.2–§6.6).

public enum CountKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case opening, closing
    public var id: String { rawValue }
    public var title: String { self == .opening ? "Opening" : "Closing" }
}

public enum CountState: String, Codable, Sendable {
    /// A person entered or accepted the value.
    case confirmed
    /// "Count as 0" in the Finish review.
    case zeroed
    /// "Skip" in the Finish review: deliberately not counted.
    case skipped
}

/// Someone changed a value another person had entered (spec §6.5: never overwritten silently).
public struct CountChange: Hashable, Sendable, Codable {
    public var from: Qty?
    public var to: Qty?
    public var by: String
    public var at: Date

    public init(from: Qty?, to: Qty?, by: String, at: Date) {
        self.from = from
        self.to = to
        self.by = by
        self.at = at
    }
}

public struct CountEntry: Hashable, Sendable {
    public var itemId: String
    public var date: LocalDate
    public var kind: CountKind
    public var value: Qty?
    public var state: CountState
    public var countedBy: String?
    public var countedAt: Date?
    public var checkConfirmed: Bool
    public var lastChange: CountChange?

    public init(itemId: String, date: LocalDate, kind: CountKind, value: Qty?, state: CountState = .confirmed,
                countedBy: String? = nil, countedAt: Date? = nil, checkConfirmed: Bool = false, lastChange: CountChange? = nil) {
        self.itemId = itemId
        self.date = date
        self.kind = kind
        self.value = value
        self.state = state
        self.countedBy = countedBy
        self.countedAt = countedAt
        self.checkConfirmed = checkConfirmed
        self.lastChange = lastChange
    }

    /// Has a number (entered, accepted or counted as 0). Skipped entries don't.
    public var isCounted: Bool { value != nil && state != .skipped }

    /// Document id: one entry per item, day and kind.
    public static func documentId(date: LocalDate, kind: CountKind, itemId: String) -> String {
        "\(date.iso)_\(kind.rawValue)_\(itemId)"
    }

    /// The change record to store when `me` writes `newValue` over this entry.
    /// Only recorded when it overwrites someone else's number.
    public func change(writing newValue: Qty?, by me: String, at now: Date) -> CountChange? {
        guard let countedBy, countedBy != me, value != nil, value != newValue else { return lastChange }
        return CountChange(from: value, to: newValue, by: me, at: now)
    }
}

/// A delivery confirmed from an invoice (milestone 6). Adds to that day's opening stock.
public struct Delivery: Hashable, Sendable {
    public var itemId: String
    public var date: LocalDate
    public var qty: Qty
    public var supplierName: String?
    public var confirmedAt: Date

    public init(itemId: String, date: LocalDate, qty: Qty, supplierName: String?, confirmedAt: Date) {
        self.itemId = itemId
        self.date = date
        self.qty = qty
        self.supplierName = supplierName
        self.confirmedAt = confirmedAt
    }
}

// MARK: - Pre-fill and stock on hand

public enum Stock {
    /// How far back the opening pre-fill looks for a closing count (the restaurant closes some days).
    public static let lookbackDays = 7

    /// The most recent closing count in the 7 days before `date`.
    public static func lastClosing(before date: LocalDate, closings: [LocalDate: Qty]) -> (date: LocalDate, qty: Qty)? {
        for back in 1...lookbackDays {
            let d = date.adding(days: -back)
            if let q = closings[d] { return (d, q) }
        }
        return nil
    }

    /// Opening pre-fill = last closing + everything delivered for the day (spec §6.2).
    /// Nil when there is neither (nothing to suggest).
    public static func openingPrefill(lastClosing: Qty?, deliveries: [Delivery]) -> Qty? {
        let delivered = deliveries.reduce(Qty.zero) { $0 + $1.qty }
        if lastClosing == nil && deliveries.isEmpty { return nil }
        return (lastClosing ?? .zero) + delivered
    }

    /// Opening stock including deliveries.
    /// If a person confirmed the opening count, that is used, plus deliveries confirmed *after*
    /// they counted (the goods weren't on the shelf yet). Otherwise the pre-fill.
    public static func openingStock(opening: CountEntry?, prefill: Qty?, deliveries: [Delivery]) -> Qty? {
        if let opening, opening.isCounted, let v = opening.value {
            let countedAt = opening.countedAt ?? .distantPast
            let later = deliveries.filter { $0.confirmedAt > countedAt }.reduce(Qty.zero) { $0 + $1.qty }
            return v + later
        }
        return prefill
    }

    /// Used during the day = opening stock − closing (spec §6.3 "Used", §6.9).
    public static func used(openingStock: Qty?, closing: Qty?) -> Qty? {
        guard let openingStock, let closing else { return nil }
        return openingStock - closing
    }

    /// "Pre-filled · Closing 3 + delivered 20 (Fresh Veg Co)".
    /// A closing from before yesterday names its day: "Closing 3 (Fri 4 Dec)".
    public static func prefillSource(lastClosing: (date: LocalDate, qty: Qty)?, deliveries: [Delivery],
                                     today: LocalDate, locale: Locale = .current) -> String? {
        var parts: [String] = []
        if let c = lastClosing {
            let when = c.date == today.adding(days: -1) ? "" : " (\(c.date.short))"
            parts.append("Closing \(c.qty.formatted(locale: locale))\(when)")
        }
        // Group deliveries by supplier.
        var bySupplier: [(String?, Qty)] = []
        for d in deliveries {
            if let i = bySupplier.firstIndex(where: { $0.0 == d.supplierName }) {
                bySupplier[i].1 = bySupplier[i].1 + d.qty
            } else {
                bySupplier.append((d.supplierName, d.qty))
            }
        }
        for (supplier, qty) in bySupplier {
            parts.append("delivered \(qty.formatted(locale: locale))" + (supplier.map { " (\($0))" } ?? ""))
        }
        guard !parts.isEmpty else { return nil }
        return "Pre-filled · " + parts.joined(separator: " + ")
    }
}

// MARK: - Count checks (spec §6.4)

public enum CountCheck: Hashable, Sendable {
    case out(expected: Qty)
    case muchMore(expected: Qty)
    case lessThanHalf
    case higherThanOpening

    public func message(unit: String, locale: Locale = .current) -> String {
        switch self {
        case .out(let e): "Out? Expected \(e.formatted(locale: locale)) \(unit)"
        case .muchMore(let e): "Much more than expected (\(e.formatted(locale: locale)) \(unit)). Typo?"
        case .lessThanHalf: "Less than half of last closing"
        case .higherThanOpening: "Higher than opening. Missing invoice?"
        }
    }

    /// The first rule that matches, in spec order. Nil = looks fine, or nothing to compare with.
    /// - expected: the pre-fill (Opening) or that day's opening stock (Closing).
    /// - deliveredToday: a delivery was confirmed for this item on this day.
    public static func evaluate(kind: CountKind, value: Qty, expected: Qty?, deliveredToday: Bool) -> CountCheck? {
        guard let expected else { return nil }
        if value.isZero && expected > .zero { return .out(expected: expected) }
        if value > expected * 2 && value - expected >= 1 { return .muchMore(expected: expected) }
        if kind == .opening && value < expected / 2 { return .lessThanHalf }
        if kind == .closing && value > expected && !deliveredToday { return .higherThanOpening }
        return nil
    }
}

// MARK: - Progress and flow

public enum CountFlow {
    /// The next item to count after `current`, in list order: first looks further down,
    /// then wraps to any earlier item still not counted. Nil = everything counted (open the Finish review).
    public static func nextUncounted(after current: String?, order: [String], counted: Set<String>) -> String? {
        let start = current.flatMap { order.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
        if let next = order[min(start, order.count)...].first(where: { !counted.contains($0) && $0 != current }) {
            return next
        }
        return order.first { !counted.contains($0) && $0 != current }
    }

    /// Names of other people who counted in this section within the last few minutes.
    public static func othersCounting(entries: [CountEntry], me: String, now: Date,
                                      window: TimeInterval = 5 * 60) -> [String] {
        var seen: [String] = []
        for e in entries.sorted(by: { ($0.countedAt ?? .distantPast) > ($1.countedAt ?? .distantPast) }) {
            guard let by = e.countedBy, by != me, let at = e.countedAt, now.timeIntervalSince(at) <= window else { continue }
            if !seen.contains(by) { seen.append(by) }
        }
        return seen
    }

    /// "Minh is counting too", "Minh and Linh are counting too", "3 others are counting too".
    public static func othersLabel(_ names: [String]) -> String? {
        switch names.count {
        case 0: nil
        case 1: "\(names[0]) is counting too"
        case 2: "\(names[0]) and \(names[1]) are counting too"
        default: "\(names.count) others are counting too"
        }
    }
}

// MARK: - One trading day's counts

/// A day's counts plus the closings of the 7 days before (for the pre-fill) and the day's deliveries.
/// Everything the Count, Order and Prep screens need to know about stock on a day.
public struct DayCounts: Sendable {
    public let date: LocalDate
    private var today: [String: CountEntry] = [:]        // "kind_itemId"
    private var closingsBefore: [String: [LocalDate: Qty]] = [:]
    private var deliveriesByItem: [String: [Delivery]] = [:]
    /// Days (this one and the 7 before) with at least one closing number.
    public private(set) var closingDays: Set<LocalDate> = []

    public init(date: LocalDate, entries: [CountEntry], deliveries: [Delivery]) {
        self.date = date
        let earliest = date.adding(days: -Stock.lookbackDays)
        for e in entries where e.kind == .closing && e.isCounted && e.date >= earliest && e.date <= date {
            closingDays.insert(e.date)
        }
        for e in entries {
            if e.date == date {
                today["\(e.kind.rawValue)_\(e.itemId)"] = e
            } else if e.kind == .closing, e.date < date, e.date >= earliest, e.isCounted, let v = e.value {
                closingsBefore[e.itemId, default: [:]][e.date] = v
            }
        }
        for d in deliveries where d.date == date {
            deliveriesByItem[d.itemId, default: []].append(d)
        }
    }

    public func entry(_ itemId: String, _ kind: CountKind) -> CountEntry? {
        today["\(kind.rawValue)_\(itemId)"]
    }

    public func value(_ itemId: String, _ kind: CountKind) -> Qty? {
        guard let e = entry(itemId, kind), e.isCounted else { return nil }
        return e.value
    }

    public func lastClosing(_ itemId: String) -> (date: LocalDate, qty: Qty)? {
        Stock.lastClosing(before: date, closings: closingsBefore[itemId] ?? [:])
    }

    public func deliveries(_ itemId: String) -> [Delivery] { deliveriesByItem[itemId] ?? [] }

    public func prefill(_ itemId: String) -> Qty? {
        Stock.openingPrefill(lastClosing: lastClosing(itemId)?.qty, deliveries: deliveries(itemId))
    }

    public func prefillSource(_ itemId: String, locale: Locale = .current) -> String? {
        Stock.prefillSource(lastClosing: lastClosing(itemId), deliveries: deliveries(itemId), today: date, locale: locale)
    }

    /// Opening stock including deliveries (see `Stock.openingStock`).
    public func openingStock(_ itemId: String) -> Qty? {
        Stock.openingStock(opening: entry(itemId, .opening), prefill: prefill(itemId), deliveries: deliveries(itemId))
    }

    /// What a count is compared with: the pre-fill for Opening, the opening stock for Closing.
    public func expected(_ itemId: String, _ kind: CountKind) -> Qty? {
        kind == .opening ? prefill(itemId) : openingStock(itemId)
    }

    /// The warning to show under a row, unless someone already tapped "It's right".
    public func check(_ itemId: String, _ kind: CountKind) -> CountCheck? {
        guard let e = entry(itemId, kind), e.isCounted, !e.checkConfirmed, let v = e.value else { return nil }
        return CountCheck.evaluate(kind: kind, value: v, expected: expected(itemId, kind), deliveredToday: !deliveries(itemId).isEmpty)
    }

    /// The opening value shown in a row: confirmed, or the pre-fill (shown dashed).
    public func isPrefilled(_ itemId: String) -> Bool {
        value(itemId, .opening) == nil && prefill(itemId) != nil
    }

    /// Items with a number for this kind.
    public func counted(_ kind: CountKind) -> Set<String> {
        Set(today.values.filter { $0.kind == kind && $0.isCounted }.map(\.itemId))
    }

    /// Items done for the progress bar: counted, or deliberately skipped in the Finish review.
    public func handled(_ kind: CountKind) -> Set<String> {
        Set(today.values.filter { $0.kind == kind && ($0.isCounted || $0.state == .skipped) }.map(\.itemId))
    }

    /// Entries of this kind on the day (for "who is counting").
    public func entries(_ kind: CountKind) -> [CountEntry] {
        today.values.filter { $0.kind == kind }
    }

    /// Closing value and opening stock: what was used during the day.
    public func used(_ itemId: String) -> Qty? {
        Stock.used(openingStock: openingStock(itemId), closing: value(itemId, .closing))
    }
}
