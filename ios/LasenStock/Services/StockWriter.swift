import Foundation
import Observation
import FirebaseFirestore
import LasenCore

/// Firestore field dictionaries. Pure, so they are unit-tested without a database.
enum Payload {
    static func item(_ d: ItemDraft) -> [String: Any] {
        let d = d.cleaned()
        return [
            "name": d.name,
            "unit": d.unit,
            "par": d.par.doubleValue,
            "countStock": d.countStock,
            "categoryId": d.categoryId ?? NSNull(),
            "supplierId": d.supplierId ?? NSNull(),
            "alsoCalled": d.alsoCalled,
            "packs": d.packs.map { ["name": $0.name, "size": ($0.size ?? .zero).doubleValue] },
        ]
    }

    static func newItem(_ d: ItemDraft, section: StockSection, sortOrder: Int, isNew: Bool) -> [String: Any] {
        var p = item(d)
        p["section"] = section.rawValue
        p["sortOrder"] = sortOrder
        p["isNew"] = isNew
        return p
    }

    static func supplier(_ d: SupplierDraft) -> [String: Any] {
        [
            "name": d.name.collapsingSpaces(),
            "contact": d.contact.trimmingCharacters(in: .whitespaces),
            "orderChannel": d.channel.rawValue,
            "cutoffMinutes": d.cutoff.minutes,
            "cutoffDays": Array(Set(d.days)).sorted(),
        ]
    }

    static func category(name: String) -> [String: Any] {
        ["name": name.collapsingSpaces()]
    }

    static func recipe(_ d: RecipeDraft) -> [String: Any] {
        [
            "name": d.name.collapsingSpaces(),
            "yieldItemId": d.yieldItemId ?? NSNull(),
            "yieldQty": d.yieldQty?.doubleValue ?? NSNull(),
            "yieldIsEstimate": d.yieldIsEstimate,
            "notes": d.notes.trimmingCharacters(in: .whitespacesAndNewlines),
            "ingredients": d.filledIngredients.compactMap { i -> [String: Any]? in
                guard let id = i.itemId, let q = i.qty else { return nil }
                return ["itemId": id, "qty": q.doubleValue]
            },
        ]
    }

    static func prepRecipeTask(date: LocalDate, recipe: Recipe, batches: Qty, by: String, at: Date) -> [String: Any] {
        ["tradingDate": date.iso, "section": recipe.section.rawValue, "recipeId": recipe.id ?? NSNull(),
         "batches": batches.doubleValue, "title": recipe.name, "sortOrder": recipe.sortOrder,
         "plannedBy": by, "plannedAt": at, "status": PrepTaskStatus.todo.rawValue]
    }

    static func change(_ c: CountChange?) -> Any {
        guard let c else { return NSNull() }
        return ["from": c.from?.doubleValue ?? NSNull(), "to": c.to?.doubleValue ?? NSNull(), "by": c.by, "at": c.at]
    }

    /// A count entry. `countedAt` is the phone's time, so "2 min ago" shows straight away, even offline.
    static func count(itemId: String, section: StockSection, date: LocalDate, kind: CountKind, value: Qty?,
                      state: CountState, by: String, at: Date, change: CountChange?) -> [String: Any] {
        [
            "itemId": itemId,
            "section": section.rawValue,
            "tradingDate": date.iso,
            "kind": kind.rawValue,
            "value": value?.doubleValue ?? NSNull(),
            "state": state.rawValue,
            "countedBy": by,
            "countedAt": at,
            "checkConfirmed": false,
            "lastChange": Payload.change(change),
        ]
    }

    static func countHistory(countId: String, itemId: String, date: LocalDate, kind: CountKind,
                             old: Qty?, new: Qty?, by: String, at: Date) -> [String: Any] {
        ["countId": countId, "itemId": itemId, "tradingDate": date.iso, "kind": kind.rawValue,
         "oldValue": old?.doubleValue ?? NSNull(), "newValue": new?.doubleValue ?? NSNull(),
         "changedBy": by, "changedAt": at]
    }
}

/// Every change to shared stock data goes through here.
/// Writes are applied to the phone's copy at once (the UI never waits) and tracked by
/// `SyncMonitor` until the server confirms. Each write records who and when (spec §5).
@MainActor
@Observable
final class StockWriter {
    let restaurant: DocumentReference
    let uid: String
    let sync: SyncMonitor

    init(restaurantId: String, uid: String, sync: SyncMonitor) {
        self.restaurant = Backend.db.collection("restaurants").document(restaurantId)
        self.uid = uid
        self.sync = sync
    }

    func collection(_ name: String) -> CollectionReference { restaurant.collection(name) }

    /// A new document id, made on the phone (works offline).
    func newId(in collection: String) -> String { self.collection(collection).document().documentID }

    private var updateAudit: [String: Any] {
        ["updatedAt": FieldValue.serverTimestamp(), "updatedBy": uid]
    }

    private var createAudit: [String: Any] {
        ["createdAt": FieldValue.serverTimestamp(), "createdBy": uid,
         "updatedAt": FieldValue.serverTimestamp(), "updatedBy": uid]
    }

    // MARK: Low level

    func create(_ what: String, _ ref: DocumentReference, _ data: [String: Any]) {
        let data = data.merging(createAudit) { a, _ in a }
        sync.write(what) { done in ref.setData(data, completion: done) }
    }

    func update(_ what: String, _ ref: DocumentReference, _ data: [String: Any]) {
        let data = data.merging(updateAudit) { a, _ in a }
        sync.write(what) { done in ref.setData(data, merge: true, completion: done) }
    }

    /// Several documents changed together (all or nothing).
    func batch(_ what: String, _ updates: [(DocumentReference, [String: Any])]) {
        guard !updates.isEmpty else { return }
        let audit = updateAudit
        sync.write(what) { done in
            let b = Backend.db.batch()
            for (ref, data) in updates {
                b.setData(data.merging(audit) { a, _ in a }, forDocument: ref, merge: true)
            }
            b.commit(completion: done)
        }
    }

    private var deleted: [String: Any] { ["deletedAt": FieldValue.serverTimestamp(), "deletedBy": uid] }

    // MARK: Items

    /// Creates an item and returns its id. `isNew` marks items added during a count for the Owner to review.
    @discardableResult
    func createItem(_ d: ItemDraft, section: StockSection, sortOrder: Int, isNew: Bool = false, id: String? = nil) -> String {
        let id = id ?? newId(in: "items")
        create("the new item", collection("items").document(id),
               Payload.newItem(d, section: section, sortOrder: sortOrder, isNew: isNew))
        return id
    }

    /// Saves edits. Moving to another category puts the item at the end of that category.
    func updateItem(_ item: Item, _ d: ItemDraft, newSortOrder: Int?, clearNew: Bool) {
        guard let id = item.id else { return }
        var p = Payload.item(d)
        if let newSortOrder { p["sortOrder"] = newSortOrder }
        if clearNew { p["isNew"] = false }
        update("\(d.cleaned().name)", collection("items").document(id), p)
    }

    func setCountStock(_ item: Item, _ on: Bool) {
        guard let id = item.id else { return }
        update("\(item.name)", collection("items").document(id), ["countStock": on])
    }

    func setPhoto(itemId: String, path: String?) {
        update("the photo", collection("items").document(itemId), ["photoPath": path ?? NSNull()])
    }

    /// Soft delete: past counts still refer to it.
    func deleteItem(_ item: Item) {
        guard let id = item.id else { return }
        update("deleting \(item.name)", collection("items").document(id), deleted)
    }

    func reorderItems(_ ordered: [Item]) {
        let current = Dictionary(ordered.compactMap { i in i.id.map { ($0, i.sortOrder) } }, uniquingKeysWith: { a, _ in a })
        let changes = Reorder.sortOrderChanges(orderedIds: ordered.compactMap(\.id), current: current)
        batch("the new order", changes.map { (collection("items").document($0.key), ["sortOrder": $0.value]) })
    }

    // MARK: Categories

    func addCategory(name: String, section: StockSection, sortOrder: Int) {
        var p = Payload.category(name: name)
        p["section"] = section.rawValue
        p["sortOrder"] = sortOrder
        p["isPackaging"] = false
        create("the new category", collection("categories").document(), p)
    }

    func renameCategory(_ c: Category, to name: String) {
        guard let id = c.id else { return }
        update("the category name", collection("categories").document(id), Payload.category(name: name))
    }

    /// Deletes a category. Its items move to `target` (after the items already there).
    func deleteCategory(_ c: Category, moving items: [Item], to target: Category?, targetOrders: [Int]) {
        guard let id = c.id else { return }
        var updates: [(DocumentReference, [String: Any])] = [(collection("categories").document(id), deleted)]
        if let targetId = target?.id {
            let orders = Reorder.appended(items.compactMap(\.id), after: targetOrders)
            for (itemId, order) in orders {
                updates.append((collection("items").document(itemId), ["categoryId": targetId, "sortOrder": order]))
            }
        }
        batch("deleting \(c.name)", updates)
    }

    func reorderCategories(_ ordered: [Category]) {
        let current = Dictionary(ordered.compactMap { c in c.id.map { ($0, c.sortOrder) } }, uniquingKeysWith: { a, _ in a })
        let changes = Reorder.sortOrderChanges(orderedIds: ordered.compactMap(\.id), current: current)
        batch("the new order", changes.map { (collection("categories").document($0.key), ["sortOrder": $0.value]) })
    }

    // MARK: Counts

    private func countRef(_ date: LocalDate, _ kind: CountKind, _ itemId: String) -> DocumentReference {
        collection("counts").document(CountEntry.documentId(date: date, kind: kind, itemId: itemId))
    }

    /// Saves one count. Overwriting a different value keeps a history record, and if it was
    /// someone else's number the row shows "Minh changed 2.5 → 2" (spec §6.5).
    func setCount(_ item: Item, date: LocalDate, kind: CountKind, value: Qty?, state: CountState = .confirmed,
                  existing: CountEntry?) {
        guard let itemId = item.id else { return }
        let now = Date()
        let ref = countRef(date, kind, itemId)
        let change = existing?.change(writing: value, by: uid, at: now)
        let data = Payload.count(itemId: itemId, section: item.section, date: date, kind: kind, value: value,
                                 state: state, by: uid, at: now, change: change)
        var updates: [(DocumentReference, [String: Any])] = [(ref, data)]
        if let existing, existing.value != nil, existing.value != value {
            updates.append((collection("countHistory").document(),
                            Payload.countHistory(countId: ref.documentID, itemId: itemId, date: date, kind: kind,
                                                 old: existing.value, new: value, by: uid, at: now)))
        }
        batch("\(item.name) \(kind.title.lowercased()) count", updates)
    }

    /// Removes a count (swipe → Clear). History keeps the old value.
    func clearCount(_ item: Item, date: LocalDate, kind: CountKind, existing: CountEntry) {
        guard let itemId = item.id else { return }
        let ref = countRef(date, kind, itemId)
        let history = Payload.countHistory(countId: ref.documentID, itemId: itemId, date: date, kind: kind,
                                           old: existing.value, new: nil, by: uid, at: Date())
        sync.write("clearing \(item.name)") { done in
            let b = Backend.db.batch()
            b.deleteDocument(ref)
            b.setData(history, forDocument: self.collection("countHistory").document())
            b.commit(completion: done)
        }
    }

    /// "It's right" under a count-check warning.
    func confirmCheck(_ item: Item, date: LocalDate, kind: CountKind) {
        guard let itemId = item.id else { return }
        update("\(item.name)", countRef(date, kind, itemId), ["checkConfirmed": true])
    }

    /// Accept all pre-filled opening values in a section in one tap.
    func acceptPrefills(_ values: [(Item, Qty)], date: LocalDate) {
        let now = Date()
        let updates = values.compactMap { item, qty -> (DocumentReference, [String: Any])? in
            guard let id = item.id else { return nil }
            return (countRef(date, .opening, id),
                    Payload.count(itemId: id, section: item.section, date: date, kind: .opening, value: qty,
                                  state: .confirmed, by: uid, at: now, change: nil))
        }
        batch("the opening counts", updates)
    }

    /// Records "Finish BOH closing".
    func finishCount(date: LocalDate, section: StockSection, kind: CountKind) {
        let id = "\(date.iso)_\(section.rawValue)_\(kind.rawValue)"
        update("finishing the count", collection("countSessions").document(id),
               ["tradingDate": date.iso, "section": section.rawValue, "kind": kind.rawValue,
                "finishedBy": uid, "finishedAt": Date()])
    }

    /// Mark low / clear for not-counted items.
    func setLow(_ item: Item, _ low: Bool) {
        guard let id = item.id else { return }
        update("\(item.name)", collection("items").document(id),
               low ? ["lowAt": Date(), "lowBy": uid] : ["lowAt": NSNull(), "lowBy": NSNull()])
    }

    // MARK: Recipes

    func createRecipe(_ d: RecipeDraft, section: StockSection, sortOrder: Int) {
        var p = Payload.recipe(d)
        p["section"] = section.rawValue
        p["sortOrder"] = sortOrder
        p["isDish"] = false
        create("the new recipe", collection("recipes").document("rc_" + newId(in: "recipes")), p)
    }

    func updateRecipe(_ r: Recipe, _ d: RecipeDraft) {
        guard let id = r.id else { return }
        update(d.name.collapsingSpaces(), collection("recipes").document(id), Payload.recipe(d))
    }

    func deleteRecipe(_ r: Recipe) {
        guard let id = r.id else { return }
        update("deleting \(r.name)", collection("recipes").document(id), deleted)
    }

    func reorderRecipes(_ ordered: [Recipe]) {
        let current = Dictionary(ordered.compactMap { r in r.id.map { ($0, r.sortOrder) } }, uniquingKeysWith: { a, _ in a })
        let changes = Reorder.sortOrderChanges(orderedIds: ordered.compactMap(\.id), current: current)
        batch("the new order", changes.map { (collection("recipes").document($0.key), ["sortOrder": $0.value]) })
    }

    // MARK: Prep

    nonisolated static func prepTaskId(date: LocalDate, recipeId: String) -> String { "\(date.iso)_\(recipeId)" }

    /// Plans batches of a recipe for a day. 0 removes it from the plan.
    func planRecipe(_ r: Recipe, date: LocalDate, batches: Qty) {
        guard let rid = r.id else { return }
        let ref = collection("prepTasks").document(Self.prepTaskId(date: date, recipeId: rid))
        if batches <= .zero {
            sync.write("removing \(r.name)") { done in ref.delete(completion: done) }
        } else {
            update("the prep plan", ref, Payload.prepRecipeTask(date: date, recipe: r, batches: batches, by: uid, at: Date()))
        }
    }

    func addCustomTask(_ text: String, date: LocalDate, section: StockSection, sortOrder: Int) {
        create("the task", collection("prepTasks").document(),
               ["tradingDate": date.iso, "section": section.rawValue, "customText": text.collapsingSpaces(),
                "title": text.collapsingSpaces(), "sortOrder": sortOrder, "plannedBy": uid, "plannedAt": Date(),
                "status": PrepTaskStatus.todo.rawValue])
    }

    func removeTask(_ t: PrepTaskDoc) {
        guard let id = t.id else { return }
        let ref = collection("prepTasks").document(id)
        sync.write("removing the task") { done in ref.delete(completion: done) }
    }

    /// Tick done (records who and when) or untick.
    func setTaskDone(_ t: PrepTaskDoc, _ done: Bool) {
        guard let id = t.id else { return }
        update("the prep task", collection("prepTasks").document(id),
               done ? ["status": PrepTaskStatus.done.rawValue, "doneBy": uid, "doneAt": Date(), "skipReason": NSNull()]
                    : ["status": PrepTaskStatus.todo.rawValue, "doneBy": NSNull(), "doneAt": NSNull(), "skipReason": NSNull()])
    }

    func skipTask(_ t: PrepTaskDoc, reason: String) {
        guard let id = t.id else { return }
        update("the prep task", collection("prepTasks").document(id),
               ["status": PrepTaskStatus.skipped.rawValue, "skipReason": reason.collapsingSpaces(),
                "doneBy": uid, "doneAt": Date()])
    }

    /// Returns the new issue's id (for attaching a photo).
    @discardableResult
    func raiseIssue(task: PrepTaskDoc, type: PrepIssueType, note: String, photoPath: String?) -> String {
        let ref = collection("prepIssues").document()
        create("the issue", ref,
               ["taskId": task.id ?? NSNull(), "taskTitle": task.title ?? task.customText ?? "Prep task",
                "tradingDate": task.tradingDate.iso, "type": type.rawValue, "note": note.trimmingCharacters(in: .whitespacesAndNewlines),
                "photoPath": photoPath ?? NSNull(), "raisedBy": uid, "raisedAt": Date(), "resolvedBy": NSNull(), "resolvedAt": NSNull()])
        return ref.documentID
    }

    func setIssuePhoto(issueId: String, path: String) {
        update("the photo", collection("prepIssues").document(issueId), ["photoPath": path])
    }

    func resolveIssue(_ i: PrepIssueDoc) {
        guard let id = i.id else { return }
        update("the issue", collection("prepIssues").document(id), ["resolvedBy": uid, "resolvedAt": Date()])
    }

    // MARK: Invoices

    /// Creates the invoice as "Waiting to send"; the uploader marks it "queued" once pages are up.
    func createInvoice(id: String, deliveryDate: LocalDate, pageCount: Int, isPDF: Bool) {
        create("the invoice", collection("invoices").document(id),
               ["status": InvoiceStatus.uploading.rawValue, "deliveryTradingDate": deliveryDate.iso,
                "pageCount": pageCount, "isPDF": isPDF, "scannedBy": uid, "scannedAt": Date()])
    }

    func updateLine(_ line: InvoiceLineDoc, itemId: String?, qty: Qty?, resolution: LineResolution) {
        guard let id = line.id else { return }
        update("the invoice line", collection("invoiceLines").document(id),
               ["matchedItemId": itemId ?? NSNull(), "qtyInItemUnit": qty?.doubleValue ?? NSNull(),
                "resolution": resolution.rawValue])
    }

    func dismissDuplicate(_ inv: InvoiceDoc) {
        guard let id = inv.id else { return }
        update("the invoice", collection("invoices").document(id), ["duplicateDismissed": true])
    }

    func saveInvoiceOnly(_ inv: InvoiceDoc) {
        guard let id = inv.id else { return }
        update("the invoice", collection("invoices").document(id),
               ["status": InvoiceStatus.savedOnly.rawValue, "confirmedBy": uid, "confirmedAt": Date()])
    }

    /// Confirm (spec §8 step 7): adds each line's quantity to that day's opening stock, clears
    /// Mark low for delivered items, remembers matches for this supplier, and — Owner only —
    /// updates prices with a record of the old ones.
    func confirmInvoice(_ inv: InvoiceDoc, lines: [InvoiceLineDoc], prices: [InvoicePriceDoc], items: [Item], applyPrices: Bool) {
        guard let invId = inv.id else { return }
        let now = Date()
        var updates: [(DocumentReference, [String: Any])] = []
        let delivering = lines.filter { $0.review.delivers }
        for l in delivering {
            guard let itemId = l.matchedItemId, let qty = l.qtyInItemUnit else { continue }
            updates.append((collection("deliveries").document("\(invId)_\(String(format: "%03d", l.index))"),
                            ["itemId": itemId, "tradingDate": inv.deliveryTradingDate.iso, "qty": qty.doubleValue,
                             "supplierName": inv.supplierName ?? NSNull(), "invoiceId": invId,
                             "confirmedAt": now, "confirmedBy": uid, "undoneAt": NSNull()]))
            if items.first(where: { $0.id == itemId })?.isLow == true {
                updates.append((collection("items").document(itemId), ["lowAt": NSNull(), "lowBy": NSNull()]))
            }
            if let sid = inv.supplierId, let matchId = InvoiceText.matchId(supplierId: sid, rawText: l.rawText) {
                updates.append((collection("invoiceMatches").document(matchId),
                                ["supplierId": sid, "rawNorm": InvoiceText.normalise(l.rawText), "rawText": l.rawText,
                                 "itemId": itemId, "packName": l.packName ?? NSNull()]))
            }
        }
        if applyPrices {
            for l in delivering {
                guard let itemId = l.matchedItemId,
                      let p = prices.first(where: { $0.kind == "line" && $0.index == l.index }), let newPrice = p.unitPrice,
                      newPrice != p.currentPrice else { continue }
                updates.append((collection("prices").document(itemId),
                                ["pricePerUnit": newPrice.doubleValue, "source": "invoice"]))
                updates.append((collection("priceChanges").document("\(invId)_\(String(format: "%03d", l.index))"),
                                ["itemId": itemId, "invoiceId": invId, "supplierName": inv.supplierName ?? NSNull(),
                                 "oldPrice": p.currentPrice?.doubleValue ?? NSNull(), "newPrice": newPrice.doubleValue,
                                 "changedBy": uid, "changedAt": now]))
            }
        }
        updates.append((collection("invoices").document(invId),
                        ["status": InvoiceStatus.confirmed.rawValue, "confirmedBy": uid, "confirmedAt": now,
                         "pricesApplied": applyPrices]))
        batch("the invoice", updates)
    }

    /// Owner undo (spec §8 step 8): takes the quantities back out and puts back the old prices.
    func undoInvoice(_ inv: InvoiceDoc, lines: [InvoiceLineDoc], priceChanges: [(itemId: String, oldPrice: Qty?)]) {
        guard let invId = inv.id else { return }
        let now = Date()
        var updates: [(DocumentReference, [String: Any])] = []
        for l in lines where l.review.delivers {
            updates.append((collection("deliveries").document("\(invId)_\(String(format: "%03d", l.index))"),
                            ["undoneAt": now, "undoneBy": uid]))
        }
        for c in priceChanges {
            updates.append((collection("prices").document(c.itemId),
                            ["pricePerUnit": c.oldPrice?.doubleValue ?? NSNull(), "source": "undo"]))
        }
        updates.append((collection("invoices").document(invId),
                        ["status": InvoiceStatus.undone.rawValue, "undoneBy": uid, "undoneAt": now]))
        batch("undoing the invoice", updates)
    }

    // MARK: Owner: prices, sales, menu links

    /// Price per item unit, AUD ex GST. Nil removes it (the recipe cost is used if there is one).
    func setPrice(itemId: String, _ price: Qty?) {
        let ref = collection("prices").document(itemId)
        if let price {
            update("the price", ref, ["pricePerUnit": price.doubleValue, "source": "manual"])
        } else {
            sync.write("the price") { done in ref.delete(completion: done) }
        }
    }

    /// "Sales today (ex GST)" when Square is not connected.
    func setManualSales(date: LocalDate, _ amount: Qty?) {
        let ref = collection("sales").document(date.iso)
        if let amount {
            update("the sales", ref, ["tradingDate": date.iso, "netSalesExGst": amount.doubleValue, "source": "manual"])
        } else {
            sync.write("the sales") { done in ref.delete(completion: done) }
        }
    }

    func linkMenuItem(_ menuId: String, recipeId: String?) {
        update("the menu link", collection("squareMenu").document(menuId), ["linkedRecipeId": recipeId ?? NSNull()])
    }

    /// Owner applies the price changes of an invoice that staff confirmed.
    func applyInvoicePrices(_ inv: InvoiceDoc, lines: [InvoiceLineDoc], prices: [InvoicePriceDoc]) {
        guard let invId = inv.id else { return }
        let now = Date()
        var updates: [(DocumentReference, [String: Any])] = []
        for l in lines where l.review.delivers {
            guard let itemId = l.matchedItemId,
                  let p = prices.first(where: { $0.kind == "line" && $0.index == l.index }), let newPrice = p.unitPrice,
                  newPrice != p.currentPrice else { continue }
            updates.append((collection("prices").document(itemId), ["pricePerUnit": newPrice.doubleValue, "source": "invoice"]))
            updates.append((collection("priceChanges").document("\(invId)_\(String(format: "%03d", l.index))"),
                            ["itemId": itemId, "invoiceId": invId, "supplierName": inv.supplierName ?? NSNull(),
                             "oldPrice": p.currentPrice?.doubleValue ?? NSNull(), "newPrice": newPrice.doubleValue,
                             "changedBy": uid, "changedAt": now]))
        }
        updates.append((collection("invoices").document(invId), ["pricesApplied": true]))
        batch("the prices", updates)
    }

    func updateRestaurant(_ fields: [String: Any]) {
        update("the setting", restaurant, fields)
    }

    // MARK: Orders

    /// "Sent 3:36 pm · Linh" on a supplier card.
    func markOrderSent(baseDate: LocalDate, supplierId: String?, channel: String) {
        let key = "\(baseDate.iso)_\(supplierId ?? "none")"
        update("the order", collection("orderSends").document(key),
               ["tradingDate": baseDate.iso, "supplierId": supplierId ?? NSNull(), "channel": channel,
                "sentBy": uid, "sentAt": Date()])
    }

    // MARK: Suppliers

    func createSupplier(_ d: SupplierDraft, sortOrder: Int) {
        var p = Payload.supplier(d)
        p["sortOrder"] = sortOrder
        create("the new supplier", collection("suppliers").document(), p)
    }

    func updateSupplier(_ s: Supplier, _ d: SupplierDraft) {
        guard let id = s.id else { return }
        update("\(d.name)", collection("suppliers").document(id), Payload.supplier(d))
    }

    /// Deletes a supplier; its items are left with no supplier.
    func deleteSupplier(_ s: Supplier, items: [Item]) {
        guard let id = s.id else { return }
        var updates: [(DocumentReference, [String: Any])] = [(collection("suppliers").document(id), deleted)]
        for item in items {
            if let itemId = item.id { updates.append((collection("items").document(itemId), ["supplierId": NSNull()])) }
        }
        batch("deleting \(s.name)", updates)
    }
}
