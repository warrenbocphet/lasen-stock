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
    var squareConnectedAt: Date?
    var squareLocationId: String?
    var squareLocationName: String?
    var squareLastSyncAt: Date?
    /// Days above this food cost % show red (Owner setting; default 31).
    var foodCostTargetPct: Double?

    var demo: Bool { isDemo ?? false }
    var squareConnected: Bool { squareConnectedAt != nil }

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
    var email: String?
    var role: Role
    var status: MemberStatus
    var notificationPrefs: [String: Bool]?
    var aiNoticeAcceptedAt: Date?
    var pinSet: Bool?
    var deletedAt: Date?

    var initial: String { String(name.prefix(1)).uppercased() }
    var summary: MemberSummary { MemberSummary(id: id ?? "", name: name, role: role, status: status) }
    func wants(_ notification: String, default value: Bool = true) -> Bool { notificationPrefs?[notification] ?? value }
}

struct Category: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var section: StockSection
    var name: String
    var sortOrder: Int
    var isPackaging: Bool?
    var deletedAt: Date?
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
    var deletedAt: Date?

    var channel: OrderChannel { orderChannel.flatMap(OrderChannel.init(rawValue:)) ?? .sms }
    var cutoff: TimeOfDay { cutoffMinutes ?? TimeOfDay(hour: 16) }
    var days: [Int] { cutoffDays ?? CutoffDays.all }

    var draft: SupplierDraft {
        SupplierDraft(name: name, contact: contact ?? "", channel: channel, cutoff: cutoff, days: days)
    }

    /// "SMS · cut-off 4:00 pm daily"
    var summary: String { draft.summary }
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
    /// Marked low (not-counted items): on the Order list until cleared or delivered.
    var lowAt: Date?
    var lowBy: String?

    var isCounted: Bool { countStock ?? true }
    var isLow: Bool { lowAt != nil }
    var parQty: Qty { par ?? .zero }
    var otherNames: [String] { alsoCalled ?? [] }
    var packSizes: [Pack] { packs ?? [] }
    var needsOwnerReview: Bool { isNew ?? false }

    var draft: ItemDraft {
        ItemDraft(name: name, unit: unit, par: parQty, countStock: isCounted, categoryId: categoryId,
                  supplierId: supplierId, alsoCalled: otherNames,
                  packs: packSizes.map { PackDraft(name: $0.name, size: $0.size) })
    }

    /// Search by name or any "also called" name, ignoring case and accents ("ot" finds "ớt").
    func matches(_ query: String) -> Bool {
        TextSearch.matches(query: query, name: name, otherNames: otherNames)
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
    var deletedAt: Date?

    var ingredientList: [RecipeIngredient] { ingredients ?? [] }

    var spec: RecipeSpec {
        RecipeSpec(id: id ?? "", name: name, section: section, sortOrder: sortOrder, yieldItemId: yieldItemId,
                   yieldQty: yieldQty, ingredients: ingredientList.map { RecipeIngredientSpec(itemId: $0.itemId, qty: $0.qty) })
    }

    var draft: RecipeDraft {
        RecipeDraft(name: name, yieldItemId: yieldItemId, yieldQty: yieldQty, yieldIsEstimate: yieldIsEstimate ?? false,
                    notes: notes ?? "", ingredients: ingredientList.map { .init(itemId: $0.itemId, qty: $0.qty) })
    }
}

/// Sort by the owner's order, then name (the old app's `ordCmp`).
func ownerOrder<T>(_ a: T, _ b: T, order: (T) -> Int, name: (T) -> String) -> Bool {
    OwnerOrder.inIncreasingOrder((order(a), name(a)), (order(b), name(b)))
}

/// counts/{date}_{kind}_{itemId}
struct CountDoc: Codable {
    @DocumentID var id: String?
    var itemId: String
    var tradingDate: LocalDate
    var kind: CountKind
    var section: StockSection?
    var value: Qty?
    var state: CountState?
    var countedBy: String?
    var countedAt: Date?
    var checkConfirmed: Bool?
    var lastChange: CountChange?

    var entry: CountEntry {
        CountEntry(itemId: itemId, date: tradingDate, kind: kind, value: value, state: state ?? .confirmed,
                   countedBy: countedBy, countedAt: countedAt, checkConfirmed: checkConfirmed ?? false,
                   lastChange: lastChange)
    }
}

/// deliveries/{id}: written when an invoice is confirmed (milestone 6).
struct DeliveryDoc: Codable {
    @DocumentID var id: String?
    var itemId: String
    var tradingDate: LocalDate
    var qty: Qty
    var supplierName: String?
    var invoiceId: String?
    var confirmedAt: Date?
    var undoneAt: Date?

    var delivery: Delivery {
        Delivery(itemId: itemId, date: tradingDate, qty: qty, supplierName: supplierName,
                 confirmedAt: confirmedAt ?? .distantPast)
    }
}

/// prepTasks/{date}_{recipeId} (recipe batches) or an auto id (custom tasks).
struct PrepTaskDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var tradingDate: LocalDate
    var section: StockSection
    var recipeId: String?
    var batches: Qty?
    var customText: String?
    /// Recipe name when planned, so the task still reads well if the recipe is renamed or deleted.
    var title: String?
    var sortOrder: Int?
    var plannedBy: String?
    var plannedAt: Date?
    var status: PrepTaskStatus?
    var doneBy: String?
    var doneAt: Date?
    var skipReason: String?

    var state: PrepTaskStatus { status ?? .todo }
    var isRecipe: Bool { recipeId != nil }
}

/// prepIssues/{id}: "Raise issue" on a prep task. Owners are notified and resolve it.
struct PrepIssueDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var taskId: String?
    var taskTitle: String
    var tradingDate: LocalDate
    var type: PrepIssueType
    var note: String?
    var photoPath: String?
    var raisedBy: String?
    var raisedAt: Date?
    var resolvedBy: String?
    var resolvedAt: Date?
}

/// invoices/{id}. Prices and totals are never here: they're in owner-only invoicePrices.
struct InvoiceDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var status: InvoiceStatus
    var deliveryTradingDate: LocalDate
    var pagePaths: [String]?
    var pageCount: Int?
    var isPDF: Bool?
    var scannedBy: String?
    var scannedAt: Date?
    var supplierId: String?
    var supplierName: String?
    var invoiceNumber: String?
    var invoiceDate: String?
    var lineCount: Int?
    var duplicateOf: String?
    var duplicateDismissed: Bool?
    var failureReason: String?
    var confirmedBy: String?
    var confirmedAt: Date?
    var pricesApplied: Bool?
    var undoneBy: String?
    var undoneAt: Date?

    var title: String { supplierName ?? (status == .reading || status == .queued ? "New invoice" : "Invoice") }
}

/// invoiceLines/{invoiceId}_{nnn}
struct InvoiceLineDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var invoiceId: String
    var index: Int
    var rawText: String
    var rawNorm: String?
    var lineType: InvoiceLineType
    var matchedItemId: String?
    var resolution: LineResolution
    var qtyOnInvoice: Qty?
    var packName: String?
    var qtyInItemUnit: Qty?
    var checkNote: String?
    var page: Int?

    var review: ReviewLine {
        ReviewLine(index: index, type: lineType, itemId: matchedItemId, resolution: resolution, qty: qtyInItemUnit)
    }
}

/// invoicePrices/{invoiceId}_{nnn} (kind "line") or {invoiceId}_total (kind "total"). Owner only.
struct InvoicePriceDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var kind: String
    var invoiceId: String
    var index: Int?
    var itemId: String?
    var unitPrice: Qty?
    var currentPrice: Qty?
    var changePct: Double?
    var flagged: Bool?
    var note: String?
    var total: Qty?
}

/// prices/{itemId} (Owner only): AUD ex GST per item unit.
struct PriceDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var pricePerUnit: Qty?
    var source: String?
}

/// sales/{date} (Owner only): from Square, or typed in.
struct SaleDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var tradingDate: LocalDate?
    var netSalesExGst: Qty
    var source: String?
}

/// squareMenu/{catalogId} (Owner only): a menu item or modifier, linked to a dish recipe.
struct SquareMenuDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var isModifier: Bool?
    var linkedRecipeId: String?
    var lastSoldDate: String?
}

/// squareSales/{date}_{catalogId} (Owner only): quantity sold that trading day.
struct SquareSaleDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var tradingDate: LocalDate
    var menuItemId: String
    var name: String?
    var qty: Qty
}

/// priceChanges/{id} (Owner only): old → new price, from an invoice.
struct PriceChangeDoc: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var itemId: String
    var invoiceId: String?
    var supplierName: String?
    var oldPrice: Qty?
    var newPrice: Qty
    var changedAt: Date?

    var record: PriceChangeRecord {
        PriceChangeRecord(itemId: itemId, oldPrice: oldPrice, newPrice: newPrice, supplierName: supplierName, at: changedAt ?? .distantPast)
    }
}
