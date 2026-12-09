import Foundation

/// "Linh · 2 min ago", "Minh · 7:40 am" (spec WhoWhenLabel).
public enum WhoWhen {
    public static func when(_ date: Date, now: Date, timeZone: TimeZone = TradingDayCalendar.melbourne) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "just now" }
        if seconds < 60 * 60 { return "\(Int(seconds / 60)) min ago" }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute], from: date)
        let time = TimeOfDay(hour: c.hour!, minute: c.minute!).label
        if cal.isDate(date, inSameDayAs: now) { return time }
        let d = cal.dateComponents([.year, .month, .day], from: date)
        return "\(LocalDate(year: d.year!, month: d.month!, day: d.day!).short), \(time)"
    }

    public static func label(name: String, date: Date, now: Date, timeZone: TimeZone = TradingDayCalendar.melbourne) -> String {
        "\(name) · \(when(date, now: now, timeZone: timeZone))"
    }
}

/// The calm sync line at the top-left of main screens (spec §7). Never red, never a pop-up.
public enum SyncStatusText {
    public static func text(online: Bool, pending: Int) -> String {
        if online {
            return pending == 0 ? "All synced" : "Syncing \(pending) \(pending == 1 ? "change" : "changes")…"
        }
        return pending == 0 ? "Offline · Saved on phone" : "Offline · Saved on phone · \(pending) waiting"
    }
}

/// Password rules for "Set your password" and "Change password".
public enum PasswordRules {
    public static let minLength = 8

    public static func problems(password: String, again: String) -> (longEnough: Bool, match: Bool) {
        (password.count >= minLength, !password.isEmpty && password == again)
    }
}
