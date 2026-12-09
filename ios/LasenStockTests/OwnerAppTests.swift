import Foundation
import Testing
import LasenCore
@testable import LasenStock

private let mon = LocalDate(iso: "2026-12-07")!

@Suite("Owner records")
struct OwnerDecodingTests {
    @Test func restaurantSquareFields() throws {
        let r = try Fixture.decode(Restaurant.self, ["name": "LASEN", "squareConnectedAt": Date(), "squareLocationId": "LQ85",
                                                    "squareLocationName": "LA'SEN", "foodCostTargetPct": 30])
        #expect(r.squareConnected)
        #expect(r.foodCostTargetPct == 30)
        #expect(!(try Fixture.decode(Restaurant.self, ["name": "X"])).squareConnected)
    }

    @Test func salesAndSquare() throws {
        let s = try Fixture.decode(SaleDoc.self, ["tradingDate": "2026-12-07", "netSalesExGst": 2040.45, "source": "square"])
        #expect(s.netSalesExGst == Qty("2040.45")!)
        let m = try Fixture.decode(SquareMenuDoc.self, ["name": "Roasted Chicken Vermi", "isModifier": false], id: "LTQ725")
        #expect(m.linkedRecipeId == nil)
        let sold = try Fixture.decode(SquareSaleDoc.self, ["tradingDate": "2026-12-07", "menuItemId": "LTQ725", "name": "Vermi", "qty": 3])
        #expect(sold.qty == 3)
    }

    @Test func priceChangeRecord() throws {
        let c = try Fixture.decode(PriceChangeDoc.self, ["itemId": "i_chilli", "invoiceId": "inv", "supplierName": "Fresh Veg Co",
                                                        "oldPrice": 8.2, "newPrice": 9, "changedAt": Date(timeIntervalSince1970: 5)])
        #expect(c.record.oldPrice == Qty("8.2")!)
        #expect(c.record.at == Date(timeIntervalSince1970: 5))
        let first = try Fixture.decode(PriceChangeDoc.self, ["itemId": "x", "oldPrice": NSNull(), "newPrice": 3])
        #expect(first.record.oldPrice == nil)
    }
}

@MainActor
@Suite("Owner model")
struct OwnerModelTests {
    func model() -> OwnerModel {
        let m = OwnerModel(restaurant: Backend.db.collection("restaurants").document("t"), range: mon...mon.adding(days: 2))
        m.receive(prices: ["onion": Qty("1.4")!],
                  entries: [CountEntry(itemId: "onion", date: mon, kind: .opening, value: 5),
                            CountEntry(itemId: "onion", date: mon, kind: .closing, value: 2)],
                  deliveries: [Delivery(itemId: "onion", date: mon.adding(days: 1), qty: 10, supplierName: nil, confirmedAt: .distantPast)],
                  sales: [mon: SaleDoc(netSalesExGst: 100), mon.adding(days: 1): SaleDoc(netSalesExGst: 50)],
                  menu: [SquareMenuDoc(id: "sq1", name: "Pho", linkedRecipeId: "rc_pho"), SquareMenuDoc(id: "sq2", name: "Tip")])
        return m
    }

    @Test func daysAndDayCounts() {
        let m = model()
        #expect(m.days.count == 3)
        #expect(m.day(mon).used("onion") == 3)
        // Tuesday has a delivery but no counts: pre-fill = Monday's closing + delivery.
        #expect(m.day(mon.adding(days: 1)).prefill("onion") == 12)
    }

    @Test func salesTotals() {
        let m = model()
        #expect(m.totalSales == 150)
        #expect(m.sales(on: mon) == 100)
        #expect(m.sales(on: mon.adding(days: 2)) == nil)
    }

    @Test func menuLinks() {
        #expect(model().links == ["sq1": "rc_pho"])
    }

    @Test func pricingUsesEnteredPrices() {
        #expect(model().pricing(RecipeBook([])).unitCost("onion")?.price == Qty("1.4")!)
    }
}
