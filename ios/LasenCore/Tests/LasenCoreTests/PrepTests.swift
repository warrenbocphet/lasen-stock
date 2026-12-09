import Foundation
import Testing
@testable import LasenCore

private func q(_ s: String) -> Qty { Qty(s)! }
private func ing(_ id: String, _ qty: Qty) -> RecipeIngredientSpec { RecipeIngredientSpec(itemId: id, qty: qty) }

/// Chilli Paste (makes 5 kg chilli paste) feeds BBH Master Paste (makes 2 kg), which feeds BBH soup.
private let book = RecipeBook([
    RecipeSpec(id: "rc_chilli", name: "Chilli Paste", sortOrder: 2, yieldItemId: "chillipaste", yieldQty: 5,
               ingredients: [ing("chilli", 2), ing("garlic", q("0.5")), ing("oil", 1)]),
    RecipeSpec(id: "rc_bbh", name: "BBH Master Paste", sortOrder: 1, yieldItemId: "bbhpaste", yieldQty: 2,
               ingredients: [ing("chillipaste", q("0.5")), ing("lemongrass", q("0.4"))]),
    RecipeSpec(id: "rc_soup", name: "BBH soup", sortOrder: 0, yieldItemId: "soup", yieldQty: 40,
               ingredients: [ing("bbhpaste", 1), ing("bones", 10)]),
    RecipeSpec(id: "rc_coffee", name: "Coffee Base", section: .foh, yieldItemId: "coffeebase", yieldQty: 1,
               ingredients: [ing("coffee", q("0.15"))]),
])

@Suite("How many can I make (spec §6.7)")
struct BatchesPossibleTests {
    @Test func limitedByTheScarcestIngredient() {
        let stock: [String: Qty] = ["chilli": q("0.5"), "garlic": 3, "oil": 5]
        let r = book.batchesPossible("rc_chilli") { stock[$0] }
        #expect(r?.batches == q("0.25"))
        #expect(r?.limitingItemId == "chilli")
        #expect(r?.uncounted.isEmpty == true)
    }

    @Test func uncountedIngredientsCountAsZeroAndAreListed() {
        let r = book.batchesPossible("rc_chilli") { ["chilli": 10, "oil": 10][$0] }
        #expect(r?.batches == .zero)
        #expect(r?.limitingItemId == "garlic")
        #expect(r?.uncounted == ["garlic"])
    }

    @Test func roundsDown() {
        // 1 / 0.15 = 6.666… → 6.66 (never promise more than you can make)
        #expect(book.batchesPossible("rc_coffee") { _ in 1 }?.batches == q("6.66"))
    }

    @Test func negativeStockCountsAsZero() {
        #expect(book.batchesPossible("rc_coffee") { _ in -1 }?.batches == .zero)
    }

    @Test func iHaveThisMuch() {
        #expect(book.batches("rc_chilli", ifIHave: q("2.5"), of: "chilli") == q("1.25"))
        #expect(book.batches("rc_chilli", ifIHave: 1, of: "salt") == nil)
    }

    @Test func scaledQuantities() {
        let s = book.scaled("rc_chilli", batches: q("1.5"))
        #expect(s == [ing("chilli", 3), ing("garlic", q("0.75")), ing("oil", q("1.5"))])
        #expect(book.yield("rc_chilli", batches: q("1.5")) == q("7.5"))
    }

    @Test func producers() {
        #expect(book.producer(of: "chillipaste")?.id == "rc_chilli")
        #expect(book.isRaw("chilli"))
        #expect(!book.isRaw("bbhpaste"))
        #expect(book.isSubRecipe("rc_chilli"))
        #expect(!book.isSubRecipe("rc_soup"))
    }
}

@Suite("Prep planning (spec §6.8)")
struct PrepPlanTests {
    @Test func suggestionsRoundUpToHalfBatch() {
        let par: [String: Qty] = ["chillipaste": 3, "bbhpaste": 1, "soup": 60]
        let have: [String: Qty] = ["chillipaste": 1, "bbhpaste": 2, "soup": 30]
        let s = book.suggestions(section: .boh, par: { par[$0] ?? .zero }, onHand: { have[$0] })
        // soup: (60−30)/40 = 0.75 → 1; chilli paste: (3−1)/5 = 0.4 → 0.5; bbh paste above par: none.
        #expect(s.map(\.recipeId) == ["rc_soup", "rc_chilli"])
        #expect(s.map(\.batches) == [1, q("0.5")])
    }

    @Test func noStockNumberNoSuggestion() {
        let s = book.suggestions(section: .boh, par: { _ in 10 }, onHand: { _ in nil })
        #expect(s.isEmpty)
    }

    @Test func needsAddUpAcrossRecipes() {
        let n = book.needs(plan: ["rc_chilli": 2, "rc_bbh": 1])
        #expect(n["chilli"] == 4)
        #expect(n["chillipaste"] == q("0.5"))
        #expect(n["lemongrass"] == q("0.4"))
    }

    @Test func madeInHouseShortfall() {
        // 6 batches of BBH paste need 3 kg chilli paste; 1 kg on hand → make (3−1)/5 = 0.4 batch.
        let m = book.madeInHouse(plan: ["rc_bbh": 6]) { ["chillipaste": 1][$0] }
        #expect(m.count == 1)
        #expect(m[0].itemId == "chillipaste")
        #expect(m[0].need == 3)
        #expect(m[0].recipeId == "rc_chilli")
        #expect(m[0].makeBatches == q("0.4"))
    }

    @Test func madeInHouseCountsBatchesAlreadyPlanned() {
        let m = book.madeInHouse(plan: ["rc_bbh": 6, "rc_chilli": 1]) { ["chillipaste": 1][$0] }
        #expect(m[0].makeBatches == nil)     // 1 on hand + 5 planned ≥ 3
    }

    @Test func madeInHouseEnoughOnHand() {
        let m = book.madeInHouse(plan: ["rc_bbh": 1]) { _ in 9 }
        #expect(m[0].makeBatches == nil)
    }

    @Test func ingredientCheckOnlyRawItems() {
        let check = book.ingredientCheck(plan: ["rc_bbh": 1, "rc_chilli": 1]) { ["chilli": q("0.5"), "garlic": 1][$0] }
        // chillipaste is made in-house, so it's not in the raw check.
        #expect(!check.contains { $0.itemId == "chillipaste" })
        let chilli = check.first { $0.itemId == "chilli" }
        #expect(chilli?.status == .short(q("1.5")))
        #expect(check.first { $0.itemId == "garlic" }?.status == .ok)
        #expect(check.first { $0.itemId == "oil" }?.status == .noCount)
        #expect(check.first?.itemId == "chilli")       // shortages first
    }

    @Test func subRecipesFirst() {
        // Owner order is soup, bbh, chilli — but each needs the next one made first.
        #expect(book.prepOrder(["rc_soup", "rc_bbh", "rc_chilli"]) == ["rc_chilli", "rc_bbh", "rc_soup"])
        #expect(book.prepOrder(["rc_coffee", "rc_soup"]) == ["rc_soup", "rc_coffee"])   // same sortOrder: by name
    }

    @Test func loopFallsBackToOwnerOrder() {
        let loop = RecipeBook([
            RecipeSpec(id: "a", name: "A", sortOrder: 0, yieldItemId: "x", yieldQty: 1, ingredients: [ing("y", 1)]),
            RecipeSpec(id: "b", name: "B", sortOrder: 1, yieldItemId: "y", yieldQty: 1, ingredients: [ing("x", 1)]),
        ])
        #expect(loop.prepOrder(["b", "a"]) == ["a", "b"])
    }

    @Test func zeroBatchesIgnored() {
        #expect(book.needs(plan: ["rc_chilli": 0]).isEmpty)
    }
}

@Suite("Stock on hand")
struct OnHandTests {
    let mon = LocalDate(iso: "2026-12-07")!

    @Test func closingWinsThenOpeningThenPrefill() {
        let day = DayCounts(date: mon, entries: [
            CountEntry(itemId: "a", date: mon, kind: .opening, value: 5),
            CountEntry(itemId: "a", date: mon, kind: .closing, value: 2),
            CountEntry(itemId: "b", date: mon, kind: .opening, value: 5),
            CountEntry(itemId: "c", date: mon.adding(days: -1), kind: .closing, value: 7),
        ], deliveries: [])
        #expect(day.onHand("a") == 2)
        #expect(day.onHand("b") == 5)
        #expect(day.onHand("c") == 7)
        #expect(day.onHand("z") == nil)
    }

    @Test func issueTypeLabels() {
        #expect(PrepIssueType.allCases.map(\.label) == ["Out of an ingredient", "Equipment", "Other"])
        #expect(PrepIssueType.outOfIngredient.rawValue == "out_of_ingredient")
    }
}

@Suite("Recipe editor rules")
struct RecipeDraftTests {
    typealias I = RecipeDraft.IngredientDraft

    func good() -> RecipeDraft {
        RecipeDraft(name: "Chilli Paste", yieldItemId: "chillipaste", yieldQty: 5,
                    ingredients: [I(itemId: "chilli", qty: 2), I(itemId: "garlic", qty: Qty("0.5")!)])
    }

    @Test func goodRecipe() {
        #expect(good().problems(otherNames: ["Beef Pho stock"]).isEmpty)
    }

    @Test func nameRules() {
        var d = good()
        d.name = " "
        #expect(d.problems(otherNames: []) == [.noName])
        #expect(good().problems(otherNames: ["chilli  paste"]) == [.duplicateName])
    }

    @Test func yieldRules() {
        var d = good()
        d.yieldQty = nil
        #expect(d.problems(otherNames: []) == [.yieldNeedsAmount])
        d.yieldItemId = nil
        #expect(d.problems(otherNames: []).isEmpty)       // a recipe without an output is allowed
        d.yieldQty = 3
        #expect(d.problems(otherNames: []) == [.yieldNeedsItem])
    }

    @Test func ingredientRules() {
        var d = good()
        d.ingredients.append(I(itemId: nil, qty: nil))     // blank row: ignored
        #expect(d.problems(otherNames: []).isEmpty)
        d.ingredients.append(I(itemId: "salt", qty: .zero))
        #expect(d.problems(otherNames: []) == [.ingredientNeedsAmount])
        d.ingredients = [I(itemId: "chilli", qty: 1), I(itemId: "chilli", qty: 2)]
        #expect(d.problems(otherNames: []) == [.duplicateIngredient])
        d.ingredients = [I(itemId: nil, qty: 1)]
        #expect(d.problems(otherNames: []) == [.ingredientNeedsItem])
        d.ingredients = [I(itemId: "chillipaste", qty: 1)]
        #expect(d.problems(otherNames: []) == [.usesItsOwnOutput])
    }
}
