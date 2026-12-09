import Foundation
import Testing
@testable import LasenCore

private func q(_ s: String) -> Qty { Qty(s)! }
private func ing(_ id: String, _ qty: Qty) -> RecipeIngredientSpec { RecipeIngredientSpec(itemId: id, qty: qty) }
private let mon = LocalDate(iso: "2026-12-07")!

private let book = RecipeBook([
    RecipeSpec(id: "rc_paste", name: "Chilli Paste", yieldItemId: "paste", yieldQty: 5,
               ingredients: [ing("chilli", 2), ing("oil", 1)]),
    RecipeSpec(id: "rc_bbh", name: "BBH paste", yieldItemId: "bbh", yieldQty: 2,
               ingredients: [ing("paste", 1), ing("lemongrass", q("0.5"))]),
    RecipeSpec(id: "rc_soup", name: "Bún bò Huế", yieldItemId: "soup_serve", yieldQty: 1,
               ingredients: [ing("bbh", q("0.05")), ing("noodle", q("0.2"))]),
])

@Suite("Unit cost (spec §6.9)")
struct UnitCostTests {
    @Test func enteredPriceWins() {
        let p = Pricing(prices: ["paste": 3], book: book)
        #expect(p.unitCost("paste")?.price == 3)
        #expect(p.unitCost("paste")?.source == .entered)
    }

    @Test func recipeCostDividedByYield() {
        // (2 kg × $8.20 + 1 L × $3) / 5 kg = $3.88
        let p = Pricing(prices: ["chilli": q("8.2"), "oil": 3], book: book)
        #expect(p.unitCost("paste")?.price == q("3.88"))
        #expect(p.unitCost("paste")?.source == .recipe)
    }

    @Test func recursiveThroughSubRecipes() {
        // bbh = (1 × 3.88 + 0.5 × 8) / 2 = 3.94
        let p = Pricing(prices: ["chilli": q("8.2"), "oil": 3, "lemongrass": 8], book: book)
        #expect(p.unitCost("bbh")?.price == q("3.94"))
    }

    @Test func oneMissingPriceMeansUnknown() {
        #expect(Pricing(prices: ["chilli": 8], book: book).unitCost("paste") == nil)
        #expect(Pricing(prices: [:], book: book).unitCost("nothing") == nil)
    }

    @Test func loopsDoNotHang() {
        let loop = RecipeBook([
            RecipeSpec(id: "a", name: "A", yieldItemId: "x", yieldQty: 1, ingredients: [ing("y", 1)]),
            RecipeSpec(id: "b", name: "B", yieldItemId: "y", yieldQty: 1, ingredients: [ing("x", 1)]),
        ])
        #expect(Pricing(prices: [:], book: loop).unitCost("x") == nil)
    }
}

@Suite("Daily food cost (spec §6.9)")
struct DayCostTests {
    let items = [
        CostItem(id: "brisket", section: .boh, isPackaging: false),
        CostItem(id: "pepsi", section: .foh, isPackaging: false),
        CostItem(id: "box", section: .foh, isPackaging: true),
        CostItem(id: "salt", section: .boh, isPackaging: false),
        CostItem(id: "mint", section: .boh, isPackaging: false),
        CostItem(id: "onion", section: .boh, isPackaging: false),
        CostItem(id: "cucumber", section: .boh, isPackaging: false, isCounted: false),
    ]

    func e(_ id: String, _ kind: CountKind, _ v: Qty) -> CountEntry { CountEntry(itemId: id, date: mon, kind: kind, value: v) }

    var day: DayCounts {
        DayCounts(date: mon, entries: [
            e("brisket", .opening, 10), e("brisket", .closing, 6),     // used 4 kg
            e("pepsi", .opening, 24), e("pepsi", .closing, 12),        // used 12 cans
            e("box", .opening, 5), e("box", .closing, 3),              // used 2
            e("salt", .opening, 2), e("salt", .closing, 1),            // used 1, no price
            e("mint", .opening, 1), e("mint", .closing, 2),            // went up
            e("onion", .opening, 5),                                   // no closing
        ], deliveries: [])
    }

    let pricing = Pricing(prices: ["brisket": q("14.2"), "pepsi": q("0.95"), "box": 12, "mint": 5, "onion": q("1.4"), "cucumber": 3], book: book)

    @Test func usageTimesPrice() {
        let c = CostCalculator.day(day, items: items, pricing: pricing)
        #expect(c.byBucket[.kitchen] == q("51.8"))     // 4 × 14.20 + (−1 × 5)
        #expect(c.byBucket[.bar] == q("11.4"))          // 12 × 0.95
        #expect(c.byBucket[.packaging] == 24)           // 2 × 12
        #expect(c.foodCost == q("63.2"))
        #expect(c.totalInclPackaging == q("87.2"))
        #expect(c.lines.first?.itemId == "brisket")      // highest first
    }

    @Test func warnings() {
        let c = CostCalculator.day(day, items: items, pricing: pricing)
        #expect(c.noPrice == ["salt"])
        #expect(c.negativeUsage == ["mint"])
        #expect(c.notCounted == ["onion"])              // priced and counted but no closing
        #expect(!c.notCounted.contains("cucumber"))     // not-counted items aren't expected to have counts
    }

    @Test func percentOfSales() {
        #expect(CostCalculator.percent(q("6284.5"), of: 20404) == 30.8)
        #expect(CostCalculator.percent(10, of: nil) == nil)
        #expect(CostCalculator.percent(10, of: .zero) == nil)
    }

    @Test func sumOfDays() {
        let c = CostCalculator.day(day, items: items, pricing: pricing)
        let s = CostCalculator.sum([c, c])
        #expect(s.byBucket[.bar] == q("22.8"))
        #expect(s.lines.first { $0.itemId == "brisket" }?.used == 8)
    }

    @Test func weeks() {
        #expect(CostCalculator.weekStart(mon) == mon)                                  // Monday
        #expect(CostCalculator.weekStart(LocalDate(iso: "2026-12-13")!) == mon)        // Sunday
        #expect(CostCalculator.weekStart(LocalDate(iso: "2026-12-09")!) == mon)        // Wednesday
        #expect(CostCalculator.days(from: mon, through: mon.adding(days: 2)).count == 3)
        #expect(CostCalculator.days(from: mon, through: mon.adding(days: -1)).isEmpty)
    }

    @Test func bucketLabels() {
        #expect(CostBucket.allCases.map(\.label) == ["Kitchen (BOH)", "Bar/FOH", "Packaging"])
    }
}

@Suite("Expected vs actual (spec §6.10)")
struct ExpectedUsageTests {
    @Test func expandsThroughSubRecipesToRawItems() {
        // 40 bowls → 2 kg bbh paste (1 batch) → 0.5 kg chilli paste... let's compute:
        // bowl: 0.05 bbh + 0.2 noodle. 40 bowls → 2 bbh, 8 noodle.
        // 2 bbh = 1 batch → 1 paste + 0.5 lemongrass. 1 paste = 0.2 batch → 0.4 chilli + 0.2 oil.
        let e = ExpectedUsage.expected(sold: [SoldItem(menuItemId: "sq_bbh", qty: 40)], links: ["sq_bbh": "rc_soup"], book: book)
        #expect(e["noodle"] == 8)
        #expect(e["lemongrass"] == q("0.5"))
        #expect(e["chilli"] == q("0.4"))
        #expect(e["oil"] == q("0.2"))
        #expect(e["paste"] == nil)
    }

    @Test func unlinkedMenuItemsAreIgnored() {
        #expect(ExpectedUsage.expected(sold: [SoldItem(menuItemId: "x", qty: 3)], links: [:], book: book).isEmpty)
    }

    @Test func modifiersAddUp() {
        let extraMeat = RecipeBook(book.recipes + [RecipeSpec(id: "rc_extra", name: "Extra meat", ingredients: [ing("brisket", q("0.05"))])])
        let e = ExpectedUsage.expected(sold: [SoldItem(menuItemId: "mod", qty: 6)], links: ["mod": "rc_extra"], book: extraMeat)
        #expect(e["brisket"] == q("0.3"))      // no yield: each sale is one batch
    }

    @Test func compareSortsByDollarDifference() {
        let pricing = Pricing(prices: ["brisket": 14, "noodle": 2], book: book)
        let rows = ExpectedUsage.compare(expected: ["brisket": q("8.2"), "noodle": 8], actual: ["brisket": q("9.6"), "noodle": 7, "basil": 1],
                                          pricing: pricing)
        #expect(rows.map(\.itemId) == ["brisket", "noodle", "basil"])
        #expect(rows[0].difference == q("1.4"))
        #expect(rows[0].differenceValue == q("19.6"))
        #expect(rows[1].differenceValue == -2)
        #expect(rows[2].expected == .zero)
        #expect(rows[2].differenceValue == nil)     // no price
    }
}

@Suite("What went up")
struct WhatWentUpTests {
    @Test func risesSortedByDollarsAdded() {
        let t = Date(timeIntervalSince1970: 0)
        let changes = [
            PriceChangeRecord(itemId: "brisket", oldPrice: q("14.2"), newPrice: q("15.05"), supplierName: "Southside Meats", at: t),
            PriceChangeRecord(itemId: "chilli", oldPrice: q("8.2"), newPrice: 9, supplierName: "Fresh Veg Co", at: t),
            PriceChangeRecord(itemId: "onion", oldPrice: 2, newPrice: q("1.4"), supplierName: nil, at: t),       // went down
            PriceChangeRecord(itemId: "basil", oldPrice: nil, newPrice: 3, supplierName: nil, at: t),            // first price
        ]
        let r = WhatWentUp.rises(changes, used: ["brisket": 50, "chilli": 2])
        #expect(r.map(\.itemId) == ["brisket", "chilli"])
        #expect(r[0].addedCost == q("42.5"))    // 0.85 × 50
        #expect(r[0].pct == 6)
        #expect(r[1].pct == 9.8)
    }

    @Test func latestChangeCounts() {
        let changes = [
            PriceChangeRecord(itemId: "x", oldPrice: 1, newPrice: 2, supplierName: nil, at: Date(timeIntervalSince1970: 0)),
            PriceChangeRecord(itemId: "x", oldPrice: 2, newPrice: 1, supplierName: nil, at: Date(timeIntervalSince1970: 10)),
        ]
        #expect(WhatWentUp.rises(changes, used: [:]).isEmpty)
    }
}

@Suite("Owner day status")
struct DayStatusTests {
    @Test func doneWhenEverySectionFinished() {
        #expect(DayStatus.done(finished: [.boh, .foh], sectionsWithItems: [.boh, .foh]))
        #expect(!DayStatus.done(finished: [.boh], sectionsWithItems: [.boh, .foh]))
        #expect(DayStatus.done(finished: [.boh], sectionsWithItems: [.boh]))
        #expect(!DayStatus.done(finished: [], sectionsWithItems: []))
    }

    @Test func line() {
        let p = DayStatus.parts(openingDone: true, closingDone: false, invoices: 2, prepDone: 5, prepTotal: 7, issues: 1)
        #expect(p.map(\.text) == ["Opening ✓", "Closing ✗", "Invoices 2", "Prep 5/7", "Issues 1"])
        let quiet = DayStatus.parts(openingDone: false, closingDone: false, invoices: 0, prepDone: 0, prepTotal: 0, issues: 0)
        #expect(quiet.map(\.text) == ["Opening ✗", "Closing ✗", "Invoices 0"])
    }
}
