import Foundation
import Testing
import LasenCore
@testable import LasenStock

@MainActor
@Suite("Restaurant data lists")
struct RestaurantStoreTests {
    let store = RestaurantStore(restaurantId: "demo")

    init() {
        store.receive(categories: [
            Fixture.category("cat_veg", "Veggies", order: 1),
            Fixture.category("cat_meat", "Meat", order: 0),
            Fixture.category("cat_soft", "Soft Drink", section: .foh, order: 0),
        ])
        store.receive(items: [
            Fixture.item("i_onion", "Onion", alsoCalled: ["hành"], order: 1),
            Fixture.item("i_chilli", "Long red chilli", alsoCalled: ["ớt"], order: 0),
            Fixture.item("i_garlic", "Garlic", order: 1),
            Fixture.item("i_old", "Old leek", order: 0, deleted: true),
            Fixture.item("i_brisket", "Beef Brisket", category: "cat_meat", supplier: "sup_meat"),
            Fixture.item("i_pepsi", "Pepsi", section: .foh, category: "cat_soft", unit: "can"),
        ])
        store.receive(suppliers: [Fixture.supplier("sup_meat", "Southside Meats")])
        store.receive(recipes: [
            Fixture.recipe("rc_b", "Chilli Paste", order: 1),
            Fixture.recipe("rc_a", "Beef Pho stock", order: 0),
            Fixture.recipe("rc_gone", "Old sauce", deleted: true),
            Fixture.recipe("rc_f", "Coffee Base", section: .foh),
        ])
    }

    @Test func notLoadedUntilItemsArrive() {
        let fresh = RestaurantStore(restaurantId: "x")
        #expect(!fresh.isLoaded)
        fresh.receive(items: [])
        #expect(fresh.isLoaded)
    }

    @Test func categoriesInOwnerOrderPerSection() {
        #expect(store.categories(in: .boh).map(\.name) == ["Meat", "Veggies"])
        #expect(store.categories(in: .foh).map(\.name) == ["Soft Drink"])
    }

    @Test func itemsInOwnerOrderThenName() {
        let veg = store.categories(in: .boh)[1]
        #expect(store.items(in: veg).map(\.name) == ["Long red chilli", "Garlic", "Onion"])
    }

    @Test func deletedItemsNeverShow() {
        #expect(store.item("i_old") == nil)
        #expect(!store.items.contains { $0.name == "Old leek" })
        #expect(store.itemCount(in: .boh) == 4)
    }

    @Test func searchFiltersWithinCategory() {
        let veg = store.categories(in: .boh)[1]
        #expect(store.items(in: veg, matching: "hanh").map(\.name) == ["Onion"])
        #expect(store.items(in: veg, matching: "ớt").map(\.name) == ["Long red chilli"])
        #expect(store.items(in: veg, matching: "brisket").isEmpty)
    }

    @Test func countsPerSection() {
        #expect(store.itemCount(in: .foh) == 1)
    }

    @Test func recipesPerSectionInOrderWithoutDeleted() {
        #expect(store.recipes(in: .boh).map(\.name) == ["Beef Pho stock", "Chilli Paste"])
        #expect(store.recipes(in: .boh, matching: "pho").map(\.name) == ["Beef Pho stock"])
        #expect(store.recipes(in: .foh).map(\.name) == ["Coffee Base"])
    }

    @Test func lookups() {
        #expect(store.item("i_brisket")?.name == "Beef Brisket")
        #expect(store.item(nil) == nil)
        #expect(store.item("missing") == nil)
        #expect(store.supplier("sup_meat")?.name == "Southside Meats")
        #expect(store.supplier(nil) == nil)
    }

    @Test func newSnapshotReplacesOldData() {
        store.receive(items: [Fixture.item("i_onion", "Onion")])
        #expect(store.items.count == 1)
        #expect(store.item("i_chilli") == nil)
    }
}
