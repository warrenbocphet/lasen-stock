import Foundation
import Testing
import LasenCore
@testable import LasenStock

private let mon = LocalDate(iso: "2026-12-07")!

private func closing(_ item: String, _ v: Qty) -> CountEntry {
    CountEntry(itemId: item, date: mon, kind: .closing, value: v)
}

@Suite("Order list (spec §10.4)")
struct OrderListTests {
    let suppliers = [Fixture.supplier("sup_veg", "Fresh Veg Co", order: 0), Fixture.supplier("sup_meat", "Southside Meats", order: 1)]

    var items: [Item] {
        var cucumber = Fixture.item("i_cucumber", "Cucumber", par: 3, counted: false, supplier: "sup_veg")
        cucumber.lowAt = Date()
        return [
            Fixture.item("i_chilli", "Long red chilli", par: 1, supplier: "sup_veg"),
            Fixture.item("i_onion", "Onion", par: 4, supplier: "sup_veg"),
            Fixture.item("i_garlic", "Garlic", par: 1, supplier: "sup_veg"),
            cucumber,
            Fixture.item("i_lettuce", "Lettuce", par: 2, counted: false, supplier: "sup_veg"),   // not low: hidden
            Fixture.item("i_pork", "Crispy Pork", par: 3, supplier: "sup_meat"),
            Fixture.item("i_salt", "Salt", par: 1, supplier: nil),
            Fixture.item("i_ghost", "Ghost", par: 2, supplier: "sup_deleted"),
        ]
    }

    var day: DayCounts {
        DayCounts(date: mon, entries: [closing("i_chilli", Qty("0.25")!), closing("i_onion", 6), closing("i_pork", 3),
                                       closing("i_salt", 0), closing("i_ghost", 1)], deliveries: [])
    }

    @Test func groupsBySupplierInOrderWithNoSupplierLast() {
        let g = OrderList.build(items: items, suppliers: suppliers, day: day)
        #expect(g.map(\.name) == ["Fresh Veg Co", "Southside Meats", "No supplier"])
    }

    @Test func rowsSortedToOrderFirst() {
        let veg = OrderList.build(items: items, suppliers: suppliers, day: day)[0]
        #expect(veg.rows.map(\.item.name) == ["Cucumber", "Long red chilli", "Garlic", "Onion"])
        #expect(veg.rows.map(\.line) == [.low, .order(Qty("0.75")!), .noCount, .ok])
        #expect(veg.toOrder.count == 2)
        #expect(veg.notCounted.count == 1)
        #expect(veg.atPar.count == 1)
    }

    @Test func itemsOfADeletedSupplierGoToNoSupplier() {
        let none = OrderList.build(items: items, suppliers: suppliers, day: day).last!
        #expect(none.supplier == nil)
        #expect(Set(none.rows.map(\.item.name)) == ["Salt", "Ghost"])
    }

    @Test func summaryCounts() {
        let s = OrderList.summary(OrderList.build(items: items, suppliers: suppliers, day: day))
        #expect(s.toOrder == 4)        // cucumber, chilli, salt (par 1 − 0), ghost (par 2 − 1)
        #expect(s.notCounted == 1)     // garlic
    }

    @Test func searchFilters() {
        let g = OrderList.build(items: items, suppliers: suppliers, day: day, query: "onion")
        #expect(g.count == 1)
        #expect(g[0].rows.map(\.item.name) == ["Onion"])
    }

    @Test func messageLinesOnlyWhatToOrder() {
        let veg = OrderList.build(items: items, suppliers: suppliers, day: day)[0]
        #expect(OrderList.messageLines(veg).map(\.name) == ["Cucumber", "Long red chilli"])
    }

    @Test func usedComesFromTheDay() {
        let d = DayCounts(date: mon, entries: [CountEntry(itemId: "i_onion", date: mon, kind: .opening, value: 9), closing("i_onion", 6)], deliveries: [])
        let row = OrderList.build(items: items, suppliers: suppliers, day: d)[0].rows.first { $0.item.id == "i_onion" }
        #expect(row?.used == 3)
        #expect(row?.closing == 6)
    }
}

@Suite("Cut-off reminders (spec §9)")
struct OrderReminderTests {
    let tz = TradingDayCalendar.melbourne

    func at(_ h: Int, _ m: Int = 0) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        return c.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: h, minute: m))!
    }

    var groups: [SupplierOrder] {
        let veg = Fixture.supplier("sup_veg", "Fresh Veg Co")
        let meat = Fixture.supplier("sup_meat", "Southside Meats")
        let item = Fixture.item("i", "Onion", par: 4, supplier: "sup_veg")
        return [
            SupplierOrder(supplier: veg, rows: [OrderRow(item: item, line: .order(2), closing: 2, used: nil),
                                                OrderRow(item: item, line: .low, closing: nil, used: nil)]),
            SupplierOrder(supplier: meat, rows: [OrderRow(item: item, line: .ok, closing: 9, used: nil)]),
            SupplierOrder(supplier: nil, rows: [OrderRow(item: item, line: .order(1), closing: 0, used: nil)]),
        ]
    }

    @Test func onlySuppliersWithItemsToOrder() {
        let plans = OrderReminders.plan(groups: groups, sends: [:], now: at(10), timeZone: tz)
        #expect(plans.count == 1)
        #expect(plans[0].id == "cutoff-sup_veg")
        #expect(plans[0].body == "Order for Fresh Veg Co closes at 4 pm · 2 items")
        #expect(plans[0].fireAt == at(15, 30))
    }

    @Test func alreadySentSuppliersAreSkipped() {
        let plans = OrderReminders.plan(groups: groups, sends: ["sup_veg": OrderSend(by: "linh", at: at(9))], now: at(10), timeZone: tz)
        #expect(plans.isEmpty)
    }
}
