import Foundation

// Rules for the Kitchen › Items and Suppliers setup screens (spec §10.8).

/// Units offered in the item editor. Items imported with another unit keep it.
public enum Units {
    public static let common = ["kg", "g", "L", "ml", "pcs", "can", "bottle", "pack", "box", "bag",
                                "tray", "roll", "sleeve", "portion", "bunch", "dozen"]

    /// The common units, plus `current` if it isn't one of them.
    public static func choices(including current: String?) -> [String] {
        guard let current, !current.isEmpty, !common.contains(current) else { return common }
        return common + [current]
    }
}

// MARK: - Reordering

public enum Reorder {
    /// Same result as SwiftUI's `Array.move(fromOffsets:toOffset:)`, without SwiftUI.
    public static func moving<T>(_ list: [T], fromOffsets source: IndexSet, toOffset destination: Int) -> [T] {
        let moved = source.map { list[$0] }
        var rest: [T] = []
        var insertAt = destination
        for (i, x) in list.enumerated() {
            if source.contains(i) {
                if i < destination { insertAt -= 1 }
            } else {
                rest.append(x)
            }
        }
        insertAt = max(0, min(insertAt, rest.count))
        rest.insert(contentsOf: moved, at: insertAt)
        return rest
    }

    /// New `sortOrder` 0, 1, 2… for the ids in their new order. Returns only the ids whose value
    /// changes, so a drag writes as few documents as possible.
    public static func sortOrderChanges(orderedIds: [String], current: [String: Int]) -> [String: Int] {
        var changes: [String: Int] = [:]
        for (index, id) in orderedIds.enumerated() where current[id] != index {
            changes[id] = index
        }
        return changes
    }

    /// The sortOrder for something added at the end of a list.
    public static func nextSortOrder(after existing: [Int]) -> Int {
        (existing.max() ?? -1) + 1
    }

    /// sortOrders for items moved into another category: placed after the items already there,
    /// keeping their own relative order.
    public static func appended(_ movingIds: [String], after existing: [Int]) -> [String: Int] {
        let start = nextSortOrder(after: existing)
        var result: [String: Int] = [:]
        for (i, id) in movingIds.enumerated() { result[id] = start + i }
        return result
    }
}

// MARK: - Item editor

public struct PackDraft: Hashable, Sendable {
    public var name: String
    public var size: Qty?

    public init(name: String, size: Qty?) {
        self.name = name
        self.size = size
    }
}

public enum ItemProblem: Hashable, Sendable {
    case noName
    case duplicateName
    case noUnit
    case noCategory
    case negativePar
    case packNeedsName
    case packNeedsSize
    case duplicatePack

    public var message: String {
        switch self {
        case .noName: "Type a name."
        case .duplicateName: "An item with this name is already in this section."
        case .noUnit: "Choose a unit."
        case .noCategory: "Choose a category."
        case .negativePar: "Par level can't be below 0."
        case .packNeedsName: "Give each pack size a name, e.g. box."
        case .packNeedsSize: "Each pack size needs an amount above 0."
        case .duplicatePack: "Two pack sizes have the same name."
        }
    }
}

public struct ItemDraft: Hashable, Sendable {
    public var name: String
    public var unit: String
    public var par: Qty
    public var countStock: Bool
    public var categoryId: String?
    public var supplierId: String?
    public var alsoCalled: [String]
    public var packs: [PackDraft]

    public init(name: String = "", unit: String = "kg", par: Qty = .zero, countStock: Bool = true,
                categoryId: String? = nil, supplierId: String? = nil,
                alsoCalled: [String] = [], packs: [PackDraft] = []) {
        self.name = name
        self.unit = unit
        self.par = par
        self.countStock = countStock
        self.categoryId = categoryId
        self.supplierId = supplierId
        self.alsoCalled = alsoCalled
        self.packs = packs
    }

    /// Trimmed text, empty "also called" names removed, duplicates (ignoring case) removed,
    /// and blank pack rows dropped.
    public func cleaned() -> ItemDraft {
        var d = self
        d.name = name.collapsingSpaces()
        d.unit = unit.trimmingCharacters(in: .whitespaces)
        var seen = Set<String>()
        d.alsoCalled = alsoCalled
            .map { $0.collapsingSpaces() }
            .filter { !$0.isEmpty && $0.lowercased() != d.name.lowercased() && seen.insert($0.lowercased()).inserted }
        d.packs = packs
            .map { PackDraft(name: $0.name.collapsingSpaces(), size: $0.size) }
            .filter { !($0.name.isEmpty && $0.size == nil) }
        return d
    }

    /// Problems that stop saving. `otherNames` = names of the other items in the same section.
    public func problems(otherNames: [String]) -> [ItemProblem] {
        let d = cleaned()
        var p: [ItemProblem] = []
        if d.name.isEmpty { p.append(.noName) }
        if !d.name.isEmpty, otherNames.contains(where: { $0.collapsingSpaces().caseInsensitiveCompare(d.name) == .orderedSame }) {
            p.append(.duplicateName)
        }
        if d.unit.isEmpty { p.append(.noUnit) }
        if d.categoryId == nil { p.append(.noCategory) }
        if d.par < .zero { p.append(.negativePar) }
        if d.packs.contains(where: { $0.name.isEmpty }) { p.append(.packNeedsName) }
        if d.packs.contains(where: { ($0.size ?? .zero) <= .zero }) { p.append(.packNeedsSize) }
        let packNames = d.packs.map { $0.name.lowercased() }.filter { !$0.isEmpty }
        if Set(packNames).count != packNames.count { p.append(.duplicatePack) }
        return p
    }
}

// MARK: - Suppliers

public enum OrderChannel: String, Codable, Sendable, CaseIterable, Identifiable {
    case sms, whatsapp, email, phone

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .sms: "SMS"
        case .whatsapp: "WhatsApp"
        case .email: "Email"
        case .phone: "Phone"
        }
    }

    public var contactPrompt: String {
        self == .email ? "orders@supplier.com" : "0412 555 018"
    }
}

/// Order cut-off days: 1 = Monday … 7 = Sunday.
public enum CutoffDays {
    public static let all = [1, 2, 3, 4, 5, 6, 7]
    static let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    public static let letters = ["M", "T", "W", "T", "F", "S", "S"]

    /// "daily", "Mon–Sat", "Mon, Thu".
    public static func label(_ days: [Int]) -> String {
        let d = Array(Set(days.filter { (1...7).contains($0) })).sorted()
        if d.isEmpty { return "no days" }
        if d.count == 7 { return "daily" }
        let isRun = d.count >= 3 && d.last! - d.first! == d.count - 1
        if isRun { return "\(names[d.first! - 1])–\(names[d.last! - 1])" }
        return d.map { names[$0 - 1] }.joined(separator: ", ")
    }

    /// Calendar weekday (1 = Sunday … 7 = Saturday) → our day (1 = Monday … 7 = Sunday).
    public static func fromCalendarWeekday(_ weekday: Int) -> Int {
        weekday == 1 ? 7 : weekday - 1
    }
}

public enum SupplierProblem: Hashable, Sendable {
    case noName
    case duplicateName
    case noDays
    case badEmail
    case badPhone

    public var message: String {
        switch self {
        case .noName: "Type the supplier's name."
        case .duplicateName: "There is already a supplier with this name."
        case .noDays: "Choose at least one order day."
        case .badEmail: "This doesn't look like an email address."
        case .badPhone: "This doesn't look like a phone number."
        }
    }
}

public struct SupplierDraft: Hashable, Sendable {
    public var name: String
    public var contact: String
    public var channel: OrderChannel
    public var cutoff: TimeOfDay
    public var days: [Int]

    public init(name: String = "", contact: String = "", channel: OrderChannel = .sms,
                cutoff: TimeOfDay = TimeOfDay(hour: 16), days: [Int] = CutoffDays.all) {
        self.name = name
        self.contact = contact
        self.channel = channel
        self.cutoff = cutoff
        self.days = days
    }

    /// The contact may be left empty: Send then opens the share sheet.
    public func problems(otherNames: [String]) -> [SupplierProblem] {
        var p: [SupplierProblem] = []
        let n = name.collapsingSpaces()
        if n.isEmpty { p.append(.noName) }
        if !n.isEmpty, otherNames.contains(where: { $0.collapsingSpaces().caseInsensitiveCompare(n) == .orderedSame }) {
            p.append(.duplicateName)
        }
        if days.isEmpty { p.append(.noDays) }
        let c = contact.trimmingCharacters(in: .whitespaces)
        if !c.isEmpty {
            if channel == .email {
                if !Self.looksLikeEmail(c) { p.append(.badEmail) }
            } else if !Self.looksLikePhone(c) {
                p.append(.badPhone)
            }
        }
        return p
    }

    /// "SMS · cut-off 4:00 pm daily"
    public var summary: String {
        "\(channel.label) · cut-off \(cutoff.label) \(CutoffDays.label(days))"
    }

    static func looksLikeEmail(_ s: String) -> Bool {
        let parts = s.split(separator: "@")
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !s.contains(" ")
    }

    static func looksLikePhone(_ s: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "+0123456789 ()-")
        let digits = s.filter(\.isNumber).count
        return s.unicodeScalars.allSatisfy(allowed.contains) && (8...15).contains(digits)
    }
}

// MARK: - Photos

public enum ImageSizing {
    /// Fits a picture inside `maxLongEdge`, keeping its shape. Never enlarges.
    public static func fit(width: Double, height: Double, maxLongEdge: Double) -> (width: Double, height: Double) {
        guard width > 0, height > 0 else { return (0, 0) }
        let longEdge = max(width, height)
        guard longEdge > maxLongEdge else { return (width, height) }
        let scale = maxLongEdge / longEdge
        return ((width * scale).rounded(), (height * scale).rounded())
    }
}

extension String {
    /// Trims, and turns runs of spaces into one ("  Long   red chilli " → "Long red chilli").
    public func collapsingSpaces() -> String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
