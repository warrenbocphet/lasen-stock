import Foundation
import Testing
@testable import LasenCore

/// Builds an instant from Melbourne wall-clock time.
func melb(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TradingDayCalendar.melbourne
    return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

@Suite("Trading day (spec §6.1)")
struct TradingDayTests {
    let cal = TradingDayCalendar()

    @Test func closingAfterMidnightBelongsToPreviousDay() {
        // 12:20 am Tuesday 8 Dec → Monday 7 Dec
        #expect(cal.tradingDate(at: melb(2026, 12, 8, 0, 20)) == LocalDate(year: 2026, month: 12, day: 7))
    }

    @Test func justBeforeAndAtCutOff() {
        #expect(cal.tradingDate(at: melb(2026, 12, 8, 3, 59)).iso == "2026-12-07")
        #expect(cal.tradingDate(at: melb(2026, 12, 8, 4, 0)).iso == "2026-12-08")
    }

    @Test func normalDaytime() {
        #expect(cal.tradingDate(at: melb(2026, 12, 7, 9, 30)).iso == "2026-12-07")
        #expect(cal.tradingDate(at: melb(2026, 12, 7, 23, 59)).iso == "2026-12-07")
    }

    @Test func crossesMonthAndYear() {
        #expect(cal.tradingDate(at: melb(2027, 1, 1, 1, 0)).iso == "2026-12-31")
        #expect(cal.tradingDate(at: melb(2026, 3, 1, 2, 0)).iso == "2026-02-28")
    }

    @Test func ownerAdjustedStart() {
        let five = TradingDayCalendar(startMinutes: 5 * 60)
        #expect(five.tradingDate(at: melb(2026, 12, 8, 4, 30)).iso == "2026-12-07")
        let midnight = TradingDayCalendar(startMinutes: 0)
        #expect(midnight.tradingDate(at: melb(2026, 12, 8, 0, 20)).iso == "2026-12-08")
    }

    @Test func daylightSavingStartDay() {
        // Melbourne clocks jump 2:00 → 3:00 am on Sun 4 Oct 2026.
        #expect(cal.tradingDate(at: melb(2026, 10, 4, 3, 30)).iso == "2026-10-03")
        #expect(cal.tradingDate(at: melb(2026, 10, 4, 4, 0)).iso == "2026-10-04")
    }

    @Test func daylightSavingEndDay() {
        // Melbourne clocks fall back 3:00 → 2:00 am on Sun 5 Apr 2026.
        #expect(cal.tradingDate(at: melb(2026, 4, 5, 2, 30)).iso == "2026-04-04")
        #expect(cal.tradingDate(at: melb(2026, 4, 5, 4, 1)).iso == "2026-04-05")
    }

    @Test func startAndEndOfDay() {
        let d = LocalDate(year: 2026, month: 12, day: 7)
        #expect(cal.start(of: d) == melb(2026, 12, 7, 4, 0))
        #expect(cal.end(of: d) == melb(2026, 12, 8, 4, 0))
        #expect(cal.startLabel == "4:00 am")
    }
}

@Suite("LocalDate")
struct LocalDateTests {
    @Test func isoRoundTrip() {
        let d = LocalDate(iso: "2026-12-07")!
        #expect(d.iso == "2026-12-07")
        #expect(LocalDate(iso: "2026-13-01") == nil)
        #expect(LocalDate(iso: "hello") == nil)
    }

    @Test func arithmetic() {
        let d = LocalDate(iso: "2026-12-31")!
        #expect(d.adding(days: 1).iso == "2027-01-01")
        #expect(d.adding(days: -31).iso == "2026-11-30")
        #expect(LocalDate(iso: "2026-12-01")!.days(until: d) == 30)
    }

    @Test func shortLabelAndWeekday() {
        let d = LocalDate(iso: "2026-12-07")!
        #expect(d.short == "Mon 7 Dec")
        #expect(d.weekday == 2)
    }

    @Test func codableAsString() throws {
        let data = try JSONEncoder().encode(["d": LocalDate(iso: "2026-12-07")!])
        #expect(String(data: data, encoding: .utf8) == #"{"d":"2026-12-07"}"#)
        let back = try JSONDecoder().decode([String: LocalDate].self, from: data)
        #expect(back["d"]?.iso == "2026-12-07")
    }
}

@Suite("Time of day")
struct TimeOfDayTests {
    @Test func labels() {
        #expect(TimeOfDay(hour: 16).label == "4:00 pm")
        #expect(TimeOfDay(hour: 0, minute: 30).label == "12:30 am")
        #expect(TimeOfDay(hour: 12).label == "12:00 pm")
        #expect(TimeOfDay(hour: 4).label == "4:00 am")
    }
}
