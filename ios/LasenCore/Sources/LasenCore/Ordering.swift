import Foundation

// Order list (spec §6.3, §10.4).

public enum OrderLine: Hashable, Sendable {
    /// Counted, below par: order this much.
    case order(Qty)
    /// Counted, at or above par.
    case ok
    /// Counted item with no closing count on the base day.
    case noCount
    /// Not-counted item that staff marked low.
    case low

    /// Goes into the supplier message.
    public var needsOrder: Bool {
        switch self {
        case .order, .low: true
        case .ok, .noCount: false
        }
    }

    /// `order_qty = par − closing` when > 0 (spec §6.3). Not-counted items appear only when marked low.
    public static func evaluate(par: Qty, closing: Qty?, isCounted: Bool, isLow: Bool) -> OrderLine? {
        guard isCounted else { return isLow ? .low : nil }
        guard let closing else { return .noCount }
        let q = par - closing
        return q > .zero ? .order(q) : .ok
    }
}

public enum OrderBase {
    /// The closing day the list is based on: today if any closing was entered today,
    /// otherwise the most recent day with closings in the last 7 days (closed days are skipped).
    public static func date(today: LocalDate, daysWithClosings: Set<LocalDate>) -> LocalDate {
        for back in 0...Stock.lookbackDays {
            let d = today.adding(days: -back)
            if daysWithClosings.contains(d) { return d }
        }
        return today
    }
}

public struct OrderMessageLine: Hashable, Sendable {
    public var name: String
    public var unit: String
    public var line: OrderLine

    public init(name: String, unit: String, line: OrderLine) {
        self.name = name
        self.unit = unit
        self.line = line
    }
}

public enum OrderMessage {
    /// The text sent to a supplier (spec §10.4). Suppliers are in Australia, so numbers use "." always.
    ///
    ///     Hi Fresh Veg Co, order for LASEN (Docklands), Tue 8 Dec:
    ///     • Long red chilli – 0.75 kg
    ///     • Cucumber – please send (running low)
    ///     Thanks! – Linh
    public static func text(supplier: String, restaurant: String, deliveryDate: LocalDate,
                            lines: [OrderMessageLine], sender: String) -> String {
        let en = Locale(identifier: "en_AU")
        var out = ["Hi \(supplier), order for \(restaurant), \(deliveryDate.short):"]
        for l in lines {
            switch l.line {
            case .order(let q): out.append("• \(l.name) – \(q.formatted(locale: en)) \(l.unit)")
            case .low: out.append("• \(l.name) – please send (running low)")
            case .ok, .noCount: continue
            }
        }
        out.append("Thanks! – \(sender)")
        return out.joined(separator: "\n")
    }
}

public enum Cutoff {
    /// "Order by 4:00 pm · closes in 25 min" (urgent when under an hour), or "Order by 2:00 pm · Mon–Sat".
    public static func status(now: Date, timeZone: TimeZone, cutoff: TimeOfDay, days: [Int]) -> (text: String, urgent: Bool, closedToday: Bool) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.weekday, .hour, .minute], from: now)
        let day = CutoffDays.fromCalendarWeekday(c.weekday!)
        let minutesNow = c.hour! * 60 + c.minute!
        let base = "Order by \(cutoff.label)"
        let dayLabel = CutoffDays.label(days)
        if days.contains(day), minutesNow < cutoff.minutes {
            let left = cutoff.minutes - minutesNow
            if left < 60 { return ("\(base) · closes in \(left) min", true, false) }
            return (dayLabel == "daily" ? base : "\(base) · \(dayLabel)", false, false)
        }
        let closed = days.contains(day) && minutesNow >= cutoff.minutes
        return ("\(base) · \(dayLabel)", false, closed)
    }

    /// When to remind: `lead` minutes before the next cut-off (today if still ahead, else the next order day).
    public static func nextReminder(now: Date, timeZone: TimeZone, cutoff: TimeOfDay, days: [Int], leadMinutes: Int = 30) -> Date? {
        guard !days.isEmpty else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let fireMinutes = max(0, cutoff.minutes - leadMinutes)
        for offset in 0...7 {
            guard let dayStart = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)) else { continue }
            let weekday = CutoffDays.fromCalendarWeekday(cal.component(.weekday, from: dayStart))
            guard days.contains(weekday),
                  let fire = cal.date(bySettingHour: fireMinutes / 60, minute: fireMinutes % 60, second: 0, of: dayStart),
                  fire > now else { continue }
            return fire
        }
        return nil
    }
}

public enum Phone {
    /// International digits for WhatsApp links: "0412 555 018" → "61412555018", "+61 400…" → "61400…".
    public static func international(_ contact: String, countryCode: String = "61") -> String? {
        let trimmed = contact.trimmingCharacters(in: .whitespaces)
        let digits = trimmed.filter(\.isNumber)
        guard digits.count >= 8 else { return nil }
        if trimmed.hasPrefix("+") { return digits }
        if digits.hasPrefix("00") { return String(digits.dropFirst(2)) }
        if digits.hasPrefix("0") { return countryCode + digits.dropFirst() }
        return digits
    }
}
