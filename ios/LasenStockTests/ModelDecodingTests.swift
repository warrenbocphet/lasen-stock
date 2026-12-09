import Foundation
import Testing
import LasenCore
@testable import LasenStock

/// Records from the database must load even when optional fields are missing
/// (older docs, imported data). A doc that fails to decode silently disappears from lists.
@Suite("Loading database records")
struct ModelDecodingTests {
    @Test func minimalItemLoadsWithDefaults() throws {
        let item = try Fixture.decode(Item.self, [
            "section": "boh", "categoryId": "cat_veg", "name": "Onion", "unit": "kg", "sortOrder": 3,
        ], id: "i_onion")
        #expect(item.id == "i_onion")
        #expect(item.isCounted)               // "Count stock" defaults to on
        #expect(item.parQty == .zero)
        #expect(item.otherNames.isEmpty)
        #expect(item.packSizes.isEmpty)
        #expect(!item.needsOwnerReview)
        #expect(item.supplierId == nil)
    }

    @Test func fullItemLoads() throws {
        let item = try Fixture.decode(Item.self, [
            "section": "boh", "categoryId": "cat_veg", "name": "Long red chilli", "unit": "kg", "sortOrder": 0,
            "par": 0.75, "countStock": false, "supplierId": "sup_freshveg", "alsoCalled": ["ớt"],
            "packs": [["name": "box", "size": 5]], "isNew": true,
        ])
        #expect(item.parQty == Qty("0.75")!)
        #expect(!item.isCounted)
        #expect(item.otherNames == ["ớt"])
        #expect(item.packSizes == [Pack(name: "box", size: 5)])
        #expect(item.needsOwnerReview)
        #expect(item.matches("ot"))
    }

    @Test func oldAppUppercaseSectionLoads() throws {
        let item = try Fixture.decode(Item.self, [
            "section": "FOH", "categoryId": "c", "name": "Pepsi", "unit": "can", "sortOrder": 0,
        ])
        #expect(item.section == .foh)
    }

    @Test func binaryNoiseInQuantitiesIsRounded() throws {
        let item = try Fixture.decode(Item.self, [
            "section": "boh", "categoryId": "c", "name": "Star anise", "unit": "kg", "sortOrder": 0,
            "par": 0.1 + 0.2,
        ])
        #expect(item.parQty == Qty("0.3")!)
    }

    @Test func itemWithMissingNameFails() {
        #expect(throws: (any Error).self) {
            try Fixture.decode(Item.self, ["section": "boh", "categoryId": "c", "unit": "kg", "sortOrder": 0])
        }
    }

    @Test func restaurantDefaultsTo4amMelbourne() throws {
        let r = try Fixture.decode(Restaurant.self, ["name": "LASEN"])
        #expect(!r.demo)
        #expect(r.tradingCalendar.startMinutes == 240)
        #expect(r.tradingCalendar.timeZone.identifier == "Australia/Melbourne")
    }

    @Test func restaurantOwnerSettingsApply() throws {
        let r = try Fixture.decode(Restaurant.self, [
            "name": "LASEN (Demo)", "isDemo": true, "tradingDayStartMinutes": 300, "timeZone": "Australia/Sydney",
        ])
        #expect(r.demo)
        #expect(r.tradingCalendar.startLabel == "5:00 am")
        #expect(r.tradingCalendar.timeZone.identifier == "Australia/Sydney")
    }

    @Test func badTimeZoneFallsBackToMelbourne() throws {
        let r = try Fixture.decode(Restaurant.self, ["name": "X", "timeZone": "Not/AZone"])
        #expect(r.tradingCalendar.timeZone.identifier == "Australia/Melbourne")
    }

    @Test func memberLoads() throws {
        let m = try Fixture.decode(Member.self, [
            "name": "Linh", "email": "linh@demo.lasen.au", "role": "staff", "status": "active",
        ])
        #expect(m.role == .staff)
        #expect(m.status == .active)
        #expect(m.initial == "L")
    }

    @Test func memberWithUnknownRoleFails() {
        // A role the app doesn't know must not quietly become Owner or Staff.
        #expect(throws: (any Error).self) {
            try Fixture.decode(Member.self, ["name": "X", "email": "x@y", "role": "manager", "status": "active"])
        }
    }

    @Test func supplierCutOff() throws {
        let s = try Fixture.decode(Supplier.self, [
            "name": "Fresh Veg Co", "orderChannel": "sms", "cutoffMinutes": 960, "cutoffDays": [1, 2, 3, 4, 5, 6, 7], "sortOrder": 0,
        ])
        #expect(s.cutoffMinutes?.label == "4:00 pm")
        #expect(s.cutoffDays?.count == 7)
    }

    @Test func recipeLoadsIngredients() throws {
        let r = try Fixture.decode(Recipe.self, [
            "section": "boh", "name": "Chilli Paste", "yieldItemId": "i_chillipaste", "yieldQty": 5, "sortOrder": 2,
            "ingredients": [["itemId": "i_chilli", "qty": 2], ["itemId": "i_salt", "qty": 0.05]],
        ])
        #expect(r.ingredientList.count == 2)
        #expect(r.ingredientList[1].qty == Qty("0.05")!)
        #expect(r.yieldQty == 5)
    }

    @Test func recipeWithoutIngredientsLoads() throws {
        let r = try Fixture.decode(Recipe.self, ["section": "foh", "name": "Coffee Base", "sortOrder": 0])
        #expect(r.ingredientList.isEmpty)
    }
}
