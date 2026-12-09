import Foundation
import FirebaseFirestore
import LasenCore

// Firestore documents under /restaurants/{rid}/… (see firebase/firestore.rules).
// Optional fields are optional here too, so older or imported docs never fail to load;
// the computed properties give the defaults.

struct Restaurant: Codable, Identifiable {
    @DocumentID var id: String?
    var name: String
    var isDemo: Bool?
    var timeZone: String?
    var tradingDayStartMinutes: Int?
    var priceAlertPct: Double?

    var demo: Bool { isDemo ?? false }

    var tradingCalendar: TradingDayCalendar {
        TradingDayCalendar(
            timeZone: timeZone.flatMap(TimeZone.init(identifier:)) ?? TradingDayCalendar.melbourne,
            startMinutes: tradingDayStartMinutes ?? TradingDayCalendar.defaultStartMinutes
        )
    }
}

struct Member: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var email: String
    var role: Role
    var status: MemberStatus
    var notificationPrefs: [String: Bool]?

    var initial: String { String(name.prefix(1)).uppercased() }
}

struct Category: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var section: StockSection
    var name: String
    var sortOrder: Int
    var isPackaging: Bool?
}

struct Supplier: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var contact: String?
    /// sms | whatsapp | email | phone
    var orderChannel: String?
    var cutoffMinutes: TimeOfDay?
    /// 1 = Monday … 7 = Sunday
    var cutoffDays: [Int]?
    var sortOrder: Int
}

struct Pack: Codable, Hashable {
    /// carton, tray, bag, case…
    var name: String
    /// Size in the item's unit, e.g. 10 (kg).
    var size: Qty
}

struct Item: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var section: StockSection
    var categoryId: String
    var name: String
    var unit: String
    var par: Qty?
    /// false = not counted; staff just mark it low.
    var countStock: Bool?
    var supplierId: String?
    var photoPath: String?
    var alsoCalled: [String]?
    var packs: [Pack]?
    /// Added during a count; waits for the Owner to add par, supplier and price.
    var isNew: Bool?
    var sortOrder: Int
    var deletedAt: Date?

    var isCounted: Bool { countStock ?? true }
    var parQty: Qty { par ?? .zero }
    var otherNames: [String] { alsoCalled ?? [] }
    var packSizes: [Pack] { packs ?? [] }
    var needsOwnerReview: Bool { isNew ?? false }

    /// Search by name or any "also called" name, ignoring case and accents ("ot" finds "ớt").
    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return true }
        return name.localizedStandardContains(q) || otherNames.contains { $0.localizedStandardContains(q) }
    }
}

struct RecipeIngredient: Codable, Hashable {
    var itemId: String
    /// Per 1 batch, in the item's unit.
    var qty: Qty
}

struct Recipe: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var section: StockSection
    var name: String
    var notes: String?
    var yieldItemId: String?
    var yieldQty: Qty?
    var yieldIsEstimate: Bool?
    var isDish: Bool?
    var sortOrder: Int
    var ingredients: [RecipeIngredient]?

    var ingredientList: [RecipeIngredient] { ingredients ?? [] }
}

/// Sort by the owner's order, then name (the old app's `ordCmp`).
func ownerOrder<T>(_ a: T, _ b: T, order: (T) -> Int, name: (T) -> String) -> Bool {
    let (oa, ob) = (order(a), order(b))
    if oa != ob { return oa < ob }
    return name(a).localizedStandardCompare(name(b)) == .orderedAscending
}
