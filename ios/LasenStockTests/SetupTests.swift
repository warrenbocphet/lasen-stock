import Foundation
import Testing
import LasenCore
@testable import LasenStock

@Suite("What gets saved (Items and Suppliers)")
struct PayloadTests {
    @Test func itemFieldsAreCleanedAndTyped() {
        let d = ItemDraft(name: "  Long  red chilli ", unit: "kg", par: Qty("0.75")!, countStock: false,
                          categoryId: "cat_veg", supplierId: nil, alsoCalled: ["ớt", " Ớt ", ""],
                          packs: [PackDraft(name: " box ", size: 5), PackDraft(name: "", size: nil)])
        let p = Payload.item(d)
        #expect(p["name"] as? String == "Long red chilli")
        #expect(p["par"] as? Double == 0.75)
        #expect(p["countStock"] as? Bool == false)
        #expect(p["categoryId"] as? String == "cat_veg")
        #expect(p["supplierId"] is NSNull)            // clears an old supplier
        #expect(p["alsoCalled"] as? [String] == ["ớt"])
        let packs = p["packs"] as? [[String: Any]]
        #expect(packs?.count == 1)
        #expect(packs?.first?["name"] as? String == "box")
        #expect(packs?.first?["size"] as? Double == 5)
    }

    @Test func newItemAddsSectionOrderAndNewFlag() {
        let p = Payload.newItem(ItemDraft(name: "Lemongrass", categoryId: "cat_veg"), section: .boh, sortOrder: 7, isNew: true)
        #expect(p["section"] as? String == "boh")
        #expect(p["sortOrder"] as? Int == 7)
        #expect(p["isNew"] as? Bool == true)
    }

    @Test func savedItemLoadsBackTheSame() throws {
        // Round trip: what we write must decode into the same item.
        let d = ItemDraft(name: "Chips", unit: "kg", par: 10, countStock: true, categoryId: "cat_frozen",
                          supplierId: "sup_saigon", alsoCalled: ["khoai tây"], packs: [PackDraft(name: "carton", size: 10)])
        var data = Payload.newItem(d, section: .boh, sortOrder: 0, isNew: false)
        data["supplierId"] = "sup_saigon"
        let item = try Fixture.decode(Item.self, data, id: "i_chips")
        #expect(item.draft == d.cleaned())
    }

    @Test func supplierFields() {
        let d = SupplierDraft(name: " Southside  Meats ", contact: " +61 400 000 002 ", channel: .whatsapp,
                              cutoff: TimeOfDay(hour: 14), days: [6, 1, 2, 2])
        let p = Payload.supplier(d)
        #expect(p["name"] as? String == "Southside Meats")
        #expect(p["contact"] as? String == "+61 400 000 002")
        #expect(p["orderChannel"] as? String == "whatsapp")
        #expect(p["cutoffMinutes"] as? Int == 840)
        #expect(p["cutoffDays"] as? [Int] == [1, 2, 6])
    }

    @Test func savedSupplierLoadsBackTheSame() throws {
        let d = SupplierDraft(name: "Harbour Drinks", contact: "orders@harbour.example", channel: .email,
                              cutoff: TimeOfDay(hour: 16), days: [1, 4])
        var data = Payload.supplier(d)
        data["sortOrder"] = 2
        let s = try Fixture.decode(Supplier.self, data)
        #expect(s.draft == d)
        #expect(s.summary == "Email · cut-off 4:00 pm Mon, Thu")
    }

    @Test func categoryName() {
        #expect(Payload.category(name: "  Dry   Ingredients ")["name"] as? String == "Dry Ingredients")
    }
}

@Suite("Supplier defaults for older records")
struct SupplierDefaultsTests {
    @Test func missingFieldsUseSpecDefaults() throws {
        let s = try Fixture.decode(Supplier.self, ["name": "Saigon Pantry", "sortOrder": 0])
        #expect(s.channel == .sms)
        #expect(s.cutoff == TimeOfDay(hour: 16))      // 4:00 pm
        #expect(s.days == CutoffDays.all)              // daily
        #expect(s.draft.contact == "")
    }

    @Test func unknownChannelFallsBackToSMS() throws {
        let s = try Fixture.decode(Supplier.self, ["name": "X", "sortOrder": 0, "orderChannel": "fax"])
        #expect(s.channel == .sms)
    }
}

@MainActor
@Suite("Store lookups for setup screens")
struct SetupStoreTests {
    let store = RestaurantStore(restaurantId: "demo")

    init() {
        var gone = Fixture.category("cat_gone", "Old stuff")
        gone.deletedAt = Date()
        store.receive(categories: [Fixture.category("cat_veg", "Veggies"), gone])
        var oldSupplier = Fixture.supplier("sup_old", "Closed Co")
        oldSupplier.deletedAt = Date()
        store.receive(suppliers: [Fixture.supplier("sup_b", "Saigon Pantry", order: 1),
                                  Fixture.supplier("sup_a", "Fresh Veg Co", order: 0), oldSupplier])
        store.receive(items: [
            Fixture.item("i_onion", "Onion", supplier: "sup_a", order: 2),
            Fixture.item("i_chilli", "Long red chilli", supplier: "sup_a", order: 1),
            Fixture.item("i_pepsi", "Pepsi", section: .foh, category: "cat_soft", supplier: "sup_b"),
        ])
    }

    @Test func deletedCategoriesAndSuppliersAreHidden() {
        #expect(store.category("cat_gone") == nil)
        #expect(store.supplier("sup_old") == nil)
        #expect(store.categories.count == 1)
    }

    @Test func suppliersInOwnerOrder() {
        #expect(store.sortedSuppliers.map(\.name) == ["Fresh Veg Co", "Saigon Pantry"])
    }

    @Test func itemsPerSupplierAlphabetical() {
        #expect(store.items(supplier: "sup_a").map(\.name) == ["Long red chilli", "Onion"])
        #expect(store.items(supplier: "none").isEmpty)
    }

    @Test func itemsInCategoryInOwnerOrder() {
        #expect(store.items(inCategory: "cat_veg").map(\.name) == ["Long red chilli", "Onion"])
    }

    @Test func duplicateNameCheckIsPerSectionAndSkipsTheItemItself() {
        #expect(store.otherItemNames(in: .boh, excluding: "i_onion") == ["Long red chilli"])
        #expect(store.otherItemNames(in: .foh, excluding: nil) == ["Pepsi"])
    }
}

@Suite("Item ↔ editor draft")
struct ItemDraftConversionTests {
    @Test func importedItemWithMissingFieldsGivesACompleteDraft() throws {
        let item = try Fixture.decode(Item.self, ["section": "boh", "categoryId": "c", "name": "Salt", "unit": "kg", "sortOrder": 0])
        let d = item.draft
        #expect(d.par == .zero)
        #expect(d.countStock)
        #expect(d.alsoCalled.isEmpty)
        #expect(d.packs.isEmpty)
        #expect(d.problems(otherNames: []).isEmpty)
    }
}
