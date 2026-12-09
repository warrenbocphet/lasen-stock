import Foundation
import Testing
@testable import LasenCore

@Suite("Order lines (spec §6.3)")
struct OrderLineTests {
    @Test func parMinusClosing() {
        #expect(OrderLine.evaluate(par: 1, closing: Qty("0.25")!, isCounted: true, isLow: false) == .order(Qty("0.75")!))
        #expect(OrderLine.evaluate(par: 4, closing: 4, isCounted: true, isLow: false) == .ok)
        #expect(OrderLine.evaluate(par: 4, closing: 9, isCounted: true, isLow: false) == .ok)
        #expect(OrderLine.evaluate(par: 0, closing: 0, isCounted: true, isLow: false) == .ok)
    }

    @Test func noClosingCount() {
        #expect(OrderLine.evaluate(par: 4, closing: nil, isCounted: true, isLow: false) == .noCount)
    }

    @Test func notCountedItemsOnlyWhenLow() {
        #expect(OrderLine.evaluate(par: 6, closing: nil, isCounted: false, isLow: true) == .low)
        #expect(OrderLine.evaluate(par: 6, closing: nil, isCounted: false, isLow: false) == nil)
    }

    @Test func whatGoesInTheMessage() {
        #expect(OrderLine.order(1).needsOrder)
        #expect(OrderLine.low.needsOrder)
        #expect(!OrderLine.ok.needsOrder)
        #expect(!OrderLine.noCount.needsOrder)
    }
}

@Suite("Order base day")
struct OrderBaseTests {
    let tue = LocalDate(iso: "2026-12-08")!

    @Test func todayOnceClosingStarted() {
        #expect(OrderBase.date(today: tue, daysWithClosings: [tue, tue.adding(days: -1)]) == tue)
    }

    @Test func lastNightsClosingDuringTheDay() {
        #expect(OrderBase.date(today: tue, daysWithClosings: [tue.adding(days: -1)]) == tue.adding(days: -1))
    }

    @Test func skipsClosedDays() {
        let mon = LocalDate(iso: "2026-12-07")!
        #expect(OrderBase.date(today: mon, daysWithClosings: [LocalDate(iso: "2026-12-04")!]) == LocalDate(iso: "2026-12-04")!)
    }

    @Test func noClosingsUsesToday() {
        #expect(OrderBase.date(today: tue, daysWithClosings: []) == tue)
    }
}

@Suite("Supplier message (spec §10.4)")
struct OrderMessageTests {
    @Test func exactFormat() {
        let text = OrderMessage.text(
            supplier: "Fresh Veg Co", restaurant: "LASEN (Docklands)", deliveryDate: LocalDate(iso: "2026-12-08")!,
            lines: [OrderMessageLine(name: "Long red chilli", unit: "kg", line: .order(Qty("0.75")!)),
                    OrderMessageLine(name: "Onion", unit: "kg", line: .order(2)),
                    OrderMessageLine(name: "Garlic", unit: "kg", line: .ok),
                    OrderMessageLine(name: "Cucumber", unit: "kg", line: .low)],
            sender: "Linh")
        #expect(text == """
        Hi Fresh Veg Co, order for LASEN (Docklands), Tue 8 Dec:
        • Long red chilli – 0.75 kg
        • Onion – 2 kg
        • Cucumber – please send (running low)
        Thanks! – Linh
        """)
    }
}

@Suite("Cut-off times")
struct CutoffTests {
    let tz = TradingDayCalendar.melbourne
    func at(_ h: Int, _ m: Int = 0, day: Int = 8) -> Date {   // Dec 2026: 7 = Mon, 8 = Tue, 13 = Sun
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        return c.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))!
    }
    let four = TimeOfDay(hour: 16)

    @Test func dailyBeforeCutoff() {
        let s = Cutoff.status(now: at(10), timeZone: tz, cutoff: four, days: CutoffDays.all)
        #expect(s.text == "Order by 4:00 pm")
        #expect(!s.urgent)
    }

    @Test func closesSoonIsUrgent() {
        let s = Cutoff.status(now: at(15, 35), timeZone: tz, cutoff: four, days: CutoffDays.all)
        #expect(s.text == "Order by 4:00 pm · closes in 25 min")
        #expect(s.urgent)
    }

    @Test func afterCutoffShowsSchedule() {
        let s = Cutoff.status(now: at(17), timeZone: tz, cutoff: four, days: CutoffDays.all)
        #expect(s.text == "Order by 4:00 pm · daily")
        #expect(s.closedToday)
    }

    @Test func notAnOrderDay() {
        let s = Cutoff.status(now: at(10, day: 13), timeZone: tz, cutoff: TimeOfDay(hour: 14), days: [1, 2, 3, 4, 5, 6])
        #expect(s.text == "Order by 2:00 pm · Mon–Sat")
        #expect(!s.urgent && !s.closedToday)
    }

    @Test func reminderTodayIfAhead() {
        #expect(Cutoff.nextReminder(now: at(10), timeZone: tz, cutoff: four, days: CutoffDays.all) == at(15, 30))
    }

    @Test func reminderNextOrderDayIfPast() {
        // Tuesday 4:10 pm, supplier orders Mon & Thu → Thursday 3:30 pm.
        #expect(Cutoff.nextReminder(now: at(16, 10), timeZone: tz, cutoff: four, days: [1, 4]) == at(15, 30, day: 10))
    }

    @Test func noDaysNoReminder() {
        #expect(Cutoff.nextReminder(now: at(10), timeZone: tz, cutoff: four, days: []) == nil)
    }
}

@Suite("Phone numbers for WhatsApp")
struct PhoneTests {
    @Test func australianNumbers() {
        #expect(Phone.international("0412 555 018") == "61412555018")
        #expect(Phone.international("+61 400 000 002") == "61400000002")
        #expect(Phone.international("0061 400 000 002") == "61400000002")
        #expect(Phone.international("(03) 7048 4255") == "61370484255")
        #expect(Phone.international("123") == nil)
    }
}

@Suite("Closing days and short times")
struct ClosingDaysTests {
    @Test func closingDaysInTheWindow() {
        let mon = LocalDate(iso: "2026-12-07")!
        let day = DayCounts(date: mon, entries: [
            CountEntry(itemId: "a", date: mon, kind: .closing, value: 1),
            CountEntry(itemId: "a", date: LocalDate(iso: "2026-12-04")!, kind: .closing, value: 1),
            CountEntry(itemId: "b", date: LocalDate(iso: "2026-12-05")!, kind: .closing, value: nil, state: .skipped),
            CountEntry(itemId: "a", date: LocalDate(iso: "2026-12-06")!, kind: .opening, value: 1),
            CountEntry(itemId: "a", date: LocalDate(iso: "2026-11-01")!, kind: .closing, value: 1),
        ], deliveries: [])
        #expect(day.closingDays == [mon, LocalDate(iso: "2026-12-04")!])
    }

    @Test func shortLabel() {
        #expect(TimeOfDay(hour: 16).shortLabel == "4 pm")
        #expect(TimeOfDay(hour: 14, minute: 30).shortLabel == "2:30 pm")
    }
}
