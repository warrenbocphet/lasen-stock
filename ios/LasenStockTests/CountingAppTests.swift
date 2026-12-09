import Foundation
import Testing
import LasenCore
@testable import LasenStock

private let mon = LocalDate(iso: "2026-12-07")!

@Suite("Saved counts")
struct CountPayloadTests {
    let at = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func countFields() {
        let p = Payload.count(itemId: "i_onion", section: .boh, date: mon, kind: .closing, value: Qty("2.5")!,
                              state: .confirmed, by: "linh", at: at, change: nil)
        #expect(p["itemId"] as? String == "i_onion")
        #expect(p["tradingDate"] as? String == "2026-12-07")
        #expect(p["kind"] as? String == "closing")
        #expect(p["section"] as? String == "boh")
        #expect(p["value"] as? Double == 2.5)
        #expect(p["state"] as? String == "confirmed")
        #expect(p["countedBy"] as? String == "linh")
        #expect(p["checkConfirmed"] as? Bool == false)   // a new value needs a fresh check
        #expect(p["lastChange"] is NSNull)
    }

    @Test func skippedHasNoValue() {
        let p = Payload.count(itemId: "i", section: .foh, date: mon, kind: .opening, value: nil,
                              state: .skipped, by: "linh", at: at, change: nil)
        #expect(p["value"] is NSNull)
        #expect(p["state"] as? String == "skipped")
    }

    @Test func savedCountLoadsBackAsTheSameEntry() throws {
        let change = CountChange(from: Qty("2.5")!, to: 2, by: "minh", at: at)
        let p = Payload.count(itemId: "i_onion", section: .boh, date: mon, kind: .closing, value: 2,
                              state: .confirmed, by: "minh", at: at, change: change)
        let doc = try Fixture.decode(CountDoc.self, p, id: "2026-12-07_closing_i_onion")
        let e = doc.entry
        #expect(e.itemId == "i_onion")
        #expect(e.date == mon)
        #expect(e.kind == .closing)
        #expect(e.value == 2)
        #expect(e.countedBy == "minh")
        #expect(e.countedAt == at)
        #expect(e.lastChange == change)
        #expect(!e.checkConfirmed)
    }

    @Test func olderCountDocWithoutStateCountsAsConfirmed() throws {
        let doc = try Fixture.decode(CountDoc.self, ["itemId": "i", "tradingDate": "2026-12-07", "kind": "opening", "value": 3])
        #expect(doc.entry.state == .confirmed)
        #expect(doc.entry.isCounted)
    }

    @Test func historyRecord() {
        let h = Payload.countHistory(countId: "c", itemId: "i", date: mon, kind: .closing, old: Qty("2.5")!, new: nil, by: "linh", at: at)
        #expect(h["oldValue"] as? Double == 2.5)
        #expect(h["newValue"] is NSNull)
        #expect(h["changedBy"] as? String == "linh")
    }
}

@Suite("Deliveries and low marks")
struct DeliveryDecodingTests {
    @Test func deliveryLoads() throws {
        let doc = try Fixture.decode(DeliveryDoc.self, [
            "itemId": "i_chilli", "tradingDate": "2026-12-07", "qty": 20, "supplierName": "Fresh Veg Co",
            "invoiceId": "inv1", "confirmedAt": Date(timeIntervalSince1970: 100),
        ])
        #expect(doc.delivery.qty == 20)
        #expect(doc.delivery.supplierName == "Fresh Veg Co")
        #expect(doc.undoneAt == nil)
    }

    @Test func itemLowMark() throws {
        let low = try Fixture.decode(Item.self, ["section": "boh", "categoryId": "c", "name": "Cucumber", "unit": "kg",
                                                 "sortOrder": 0, "countStock": false, "lowAt": Date(), "lowBy": "linh"])
        #expect(low.isLow)
        let fine = try Fixture.decode(Item.self, ["section": "boh", "categoryId": "c", "name": "Cucumber", "unit": "kg", "sortOrder": 0])
        #expect(!fine.isLow)
    }
}

@MainActor
@Suite("Count loader")
struct CountBookTests {
    @Test func buildsTheDayFromEntriesAndDeliveries() {
        let book = CountBook(restaurant: Backend.db.collection("restaurants").document("test"), date: mon)
        #expect(!book.isLoaded)
        book.receive(entries: [
            CountEntry(itemId: "onion", date: LocalDate(iso: "2026-12-06")!, kind: .closing, value: 3),
        ])
        #expect(book.isLoaded)
        #expect(book.day.prefill("onion") == 3)
        book.receive(deliveries: [Delivery(itemId: "onion", date: mon, qty: 10, supplierName: nil, confirmedAt: Date())])
        #expect(book.day.prefill("onion") == 13)    // deliveries arriving later update the day
    }
}

@MainActor
@Suite("Navigation memory")
struct RouterTabTests {
    @Test func tabIsRememberedPerPerson() {
        let defaults = Fixture.freshDefaults()
        let r = AppRouter(uid: "linh", defaults: defaults)
        #expect(r.tab == .count)
        r.tab = .prep
        #expect(AppRouter(uid: "linh", defaults: defaults).tab == .prep)
        #expect(AppRouter(uid: "minh", defaults: defaults).tab == .count)
    }
}
