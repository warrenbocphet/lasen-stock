import Foundation

/// Counts belong to a trading day, not the calendar day (spec §6.1).
/// The trading day changes at `startMinutes` after local midnight (default 4:00 am),
/// so a closing count at 12:20 am Tuesday belongs to Monday.
public struct TradingDayCalendar: Sendable, Equatable {
    public var timeZone: TimeZone
    /// Minutes after local midnight when a new trading day starts. 240 = 4:00 am.
    public var startMinutes: Int

    public static let defaultStartMinutes = 240
    public static let melbourne = TimeZone(identifier: "Australia/Melbourne")!

    public init(timeZone: TimeZone = melbourne, startMinutes: Int = defaultStartMinutes) {
        self.timeZone = timeZone
        self.startMinutes = max(0, min(startMinutes, 23 * 60 + 59))
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c
    }

    /// The trading day an instant belongs to.
    /// Uses the local wall-clock time, so it stays right on daylight-saving change days.
    public func tradingDate(at instant: Date) -> LocalDate {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: instant)
        let date = LocalDate(year: c.year!, month: c.month!, day: c.day!)
        let minutes = c.hour! * 60 + c.minute!
        return minutes < startMinutes ? date.adding(days: -1) : date
    }

    /// The instant a trading day starts (its local start time on that date).
    public func start(of date: LocalDate) -> Date {
        let comps = DateComponents(year: date.year, month: date.month, day: date.day,
                                   hour: startMinutes / 60, minute: startMinutes % 60)
        // If the start time falls in a daylight-saving gap, Calendar moves it forward.
        return calendar.date(from: comps)!
    }

    /// The instant a trading day ends (= start of the next one).
    public func end(of date: LocalDate) -> Date {
        start(of: date.adding(days: 1))
    }

    /// "4:00 am"
    public var startLabel: String {
        TimeOfDay(minutes: startMinutes).label
    }
}

/// A local time of day stored as minutes after midnight (e.g. supplier cut-off 960 = 4:00 pm).
public struct TimeOfDay: Hashable, Codable, Sendable, Comparable {
    public var minutes: Int

    public init(minutes: Int) { self.minutes = max(0, min(minutes, 24 * 60 - 1)) }
    public init(hour: Int, minute: Int = 0) { self.init(minutes: hour * 60 + minute) }

    /// "4:00 pm", "12:30 am"
    public var label: String {
        let h24 = minutes / 60, m = minutes % 60
        let h12 = h24 % 12 == 0 ? 12 : h24 % 12
        return String(format: "%d:%02d %@", h12, m, h24 < 12 ? "am" : "pm")
    }

    /// "4 pm", "2:30 pm" (for notifications).
    public var shortLabel: String {
        minutes % 60 == 0 ? label.replacingOccurrences(of: ":00", with: "") : label
    }

    public static func < (a: TimeOfDay, b: TimeOfDay) -> Bool { a.minutes < b.minutes }

    public init(from decoder: Decoder) throws {
        self.init(minutes: try decoder.singleValueContainer().decode(Int.self))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(minutes)
    }
}
