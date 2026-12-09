import Foundation
import Testing
import LasenCore
@testable import LasenStock

private let tue = LocalDate(iso: "2026-12-08")!

@Suite("Saved recipes")
struct RecipePayloadTests {
    @Test func recipeRoundTrip() throws {
        let d = RecipeDraft(name: " Chilli  Paste ", yieldItemId: "i_chillipaste", yieldQty: 5, yieldIsEstimate: true,
                            notes: " Blend well \n", ingredients: [.init(itemId: "i_chilli", qty: 2),
                                                                    .init(itemId: nil, qty: nil),
                                                                    .init(itemId: "i_salt", qty: Qty("0.05")!)])
        var data = Payload.recipe(d)
        #expect(data["name"] as? String == "Chilli Paste")
        #expect(data["notes"] as? String == "Blend well")
        #expect((data["ingredients"] as? [[String: Any]])?.count == 2)    // blank row dropped
        data["section"] = "boh"
        data["sortOrder"] = 2
        let r = try Fixture.decode(Recipe.self, data, id: "rc_x")
        #expect(r.draft.name == "Chilli Paste")
        #expect(r.draft.yieldIsEstimate)
        #expect(r.draft.ingredients == [.init(itemId: "i_chilli", qty: 2), .init(itemId: "i_salt", qty: Qty("0.05")!)])
        let spec = r.spec
        #expect(spec.id == "rc_x")
        #expect(spec.yieldQty == 5)
        #expect(spec.ingredients.count == 2)
    }

    @Test func recipeWithoutOutput() {
        let p = Payload.recipe(RecipeDraft(name: "Mise en place"))
        #expect(p["yieldItemId"] is NSNull)
        #expect(p["yieldQty"] is NSNull)
    }
}

@Suite("Saved prep tasks")
struct PrepTaskPayloadTests {
    @Test func recipeTaskRoundTrip() throws {
        let recipe = Fixture.recipe("rc_pho", "Beef Pho stock", order: 3)
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        let data = Payload.prepRecipeTask(date: tue, recipe: recipe, batches: Qty("1.5")!, by: "minh", at: at)
        let t = try Fixture.decode(PrepTaskDoc.self, data, id: "2026-12-08_rc_pho")
        #expect(t.recipeId == "rc_pho")
        #expect(t.batches == Qty("1.5")!)
        #expect(t.title == "Beef Pho stock")
        #expect(t.state == .todo)
        #expect(t.plannedBy == "minh")
        #expect(StockWriter.prepTaskId(date: tue, recipeId: "rc_pho") == "2026-12-08_rc_pho")
    }

    @Test func customTaskWithoutStatusIsToDo() throws {
        let t = try Fixture.decode(PrepTaskDoc.self, ["tradingDate": "2026-12-08", "section": "boh", "customText": "Defrost brisket"])
        #expect(t.state == .todo)
        #expect(!t.isRecipe)
    }

    @Test func issueLoads() throws {
        let i = try Fixture.decode(PrepIssueDoc.self, ["taskTitle": "Beef Pho stock", "tradingDate": "2026-12-08",
                                                        "type": "equipment", "note": "Stove 2 broken", "resolvedAt": NSNull()])
        #expect(i.type == .equipment)
        #expect(i.resolvedAt == nil)
    }
}

private func task(_ id: String, recipe: String? = nil, text: String? = nil, status: PrepTaskStatus = .todo,
                  batches: Qty? = 1, section: StockSection = .boh) -> PrepTaskDoc {
    PrepTaskDoc(id: id, tradingDate: tue, section: section, recipeId: recipe, batches: recipe == nil ? nil : batches,
                customText: text, title: recipe ?? text, sortOrder: 0, plannedBy: "minh", plannedAt: nil,
                status: status, doneBy: nil, doneAt: nil, skipReason: nil)
}

@Suite("Prep task order (spec §6.8)")
struct PrepOrderingTests {
    let book = RecipeBook([
        RecipeSpec(id: "soup", name: "BBH soup", sortOrder: 0, yieldItemId: "s", yieldQty: 40,
                   ingredients: [RecipeIngredientSpec(itemId: "paste", qty: 1)]),
        RecipeSpec(id: "paste", name: "Chilli Paste", sortOrder: 1, yieldItemId: "paste", yieldQty: 5,
                   ingredients: [RecipeIngredientSpec(itemId: "chilli", qty: 2)]),
    ])

    @Test func subRecipesFirstThenCustomThenFinished() {
        let tasks = [task("t1", recipe: "soup"), task("t2", text: "Defrost brisket"), task("t3", recipe: "paste"),
                     task("t4", text: "Clean fridge", status: .done)]
        #expect(PrepOrdering.sorted(tasks, book: book).map(\.id) == ["t3", "t1", "t2", "t4"])
    }

    @Test func progressCountsDoneAndSkipped() {
        let tasks = [task("a", status: .done), task("b", status: .skipped), task("c")]
        #expect(PrepOrdering.progress(tasks) == (2, 3))
    }
}

@MainActor
@Suite("Prep loaders")
struct PrepBookTests {
    @Test func planPerSection() {
        let b = PrepBook(restaurant: Backend.db.collection("restaurants").document("t"), date: tue)
        #expect(!b.isLoaded)
        b.receive([task("a", recipe: "rc_pho", batches: Qty("1.5")!), task("b", recipe: "rc_coffee", section: .foh),
                   task("c", text: "Defrost")])
        #expect(b.isLoaded)
        #expect(b.plan(in: .boh) == ["rc_pho": Qty("1.5")!])
        #expect(b.tasks(in: .foh).count == 1)
    }

    @Test func openIssuesNewestFirst() {
        let store = RestaurantStore(restaurantId: "t")
        let old = PrepIssueDoc(id: "1", taskId: nil, taskTitle: "A", tradingDate: tue, type: .other, note: nil, photoPath: nil,
                               raisedBy: nil, raisedAt: Date(timeIntervalSince1970: 1), resolvedBy: nil, resolvedAt: nil)
        var new = old
        new.id = "2"
        new.raisedAt = Date(timeIntervalSince1970: 2)
        store.receive(issues: [old, new])
        #expect(store.openIssues.map(\.id) == ["2", "1"])
    }

    @Test func recipeBookFromStore() {
        let store = RestaurantStore(restaurantId: "t")
        var r = Fixture.recipe("rc_chilli", "Chilli Paste")
        r.yieldItemId = "i_chillipaste"
        r.yieldQty = 5
        store.receive(recipes: [r, Fixture.recipe("rc_old", "Old", deleted: true)])
        #expect(store.recipeBook.recipes.count == 1)
        #expect(store.recipeBook.producer(of: "i_chillipaste")?.name == "Chilli Paste")
        #expect(store.otherRecipeNames(in: .boh, excluding: "rc_chilli").isEmpty)
    }
}
