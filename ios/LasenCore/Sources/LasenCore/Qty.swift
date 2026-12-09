import Foundation

/// A stock quantity or money amount, kept as `Decimal` in the app (spec §5: never Double).
/// Firestore only stores binary numbers, so values are rounded to 4 decimal places
/// on the way in and written as plain numbers on the way out.
public struct Qty: Hashable, Comparable, Sendable, Codable, ExpressibleByIntegerLiteral, CustomStringConvertible {
    public private(set) var value: Decimal

    public static let scale = 4

    public init(_ value: Decimal) {
        self.value = Self.round(value)
    }

    public init(integerLiteral value: Int) {
        self.value = Decimal(value)
    }

    /// From a database number. Rounds away binary noise (0.30000000000000004 → 0.3).
    public init(double: Double) {
        let s = String(format: "%.\(Self.scale)f", double)
        self.init(Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")) ?? 0)
    }

    /// From text typed with "." as the decimal separator, e.g. "0.25". Nil if not a number.
    public init?(_ text: String) {
        guard let d = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        self.init(d)
    }

    public static let zero = Qty(0)

    public var isZero: Bool { value == 0 }
    public var doubleValue: Double { NSDecimalNumber(decimal: value).doubleValue }

    private static func round(_ v: Decimal) -> Decimal {
        var input = v, out = Decimal()
        NSDecimalRound(&out, &input, scale, .plain)
        return out
    }

    public static func + (a: Qty, b: Qty) -> Qty { Qty(a.value + b.value) }
    public static func - (a: Qty, b: Qty) -> Qty { Qty(a.value - b.value) }
    public static func * (a: Qty, b: Qty) -> Qty { Qty(a.value * b.value) }
    /// Division by zero returns zero rather than crashing; callers check for zero where it matters.
    public static func / (a: Qty, b: Qty) -> Qty { b.isZero ? .zero : Qty(a.value / b.value) }
    public static func < (a: Qty, b: Qty) -> Bool { a.value < b.value }

    public func clampedAtZero() -> Qty { self < .zero ? .zero : self }

    /// Rounds up to the next multiple of `step` (e.g. 0.5 batch).
    public func roundedUp(toMultipleOf step: Qty) -> Qty {
        guard !step.isZero else { return self }
        var q = (value / step.value), out = Decimal()
        NSDecimalRound(&out, &q, 0, .up)
        return Qty(out * step.value)
    }

    /// Plain "0.25" with "." — for logs and tests. Use `formatted(locale:)` in the UI.
    public var description: String { "\(value)" }

    /// Region-aware display, e.g. "0,25" on a phone set to Vietnam. Up to 3 decimals, no trailing zeros.
    public func formatted(locale: Locale = .current, maxFractionDigits: Int = 3) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = maxFractionDigits
        return f.string(from: NSDecimalNumber(decimal: value)) ?? "\(value)"
    }

    /// Money: "$14.20". AUD, always 2 decimals.
    public func money(locale: Locale = Locale(identifier: "en_AU")) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .currency
        f.currencyCode = "AUD"
        f.currencySymbol = "$"
        return f.string(from: NSDecimalNumber(decimal: value)) ?? "$\(value)"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let d = try? c.decode(Double.self) {
            self.init(double: d)
        } else if let s = try? c.decode(String.self), let q = Qty(s) {
            self = q
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a quantity"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(doubleValue)
    }
}

/// Reads a quantity typed by a person. Accepts "." or "," as the decimal separator
/// (phones set to Vietnam use a comma), ignores spaces, and rejects anything else.
/// Stock is never negative, so "-" is rejected too.
public enum QtyInput {
    public static func parse(_ text: String) -> Qty? {
        let s = text.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !s.isEmpty, s != ".",
              s.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              s.filter({ $0 == "." }).count <= 1 else { return nil }
        return Qty(s.hasPrefix(".") ? "0" + s : s)
    }

    /// The text to put back into an input field for an existing value, in the phone's format.
    public static func text(_ q: Qty?, locale: Locale = .current) -> String {
        guard let q else { return "" }
        return q.formatted(locale: locale, maxFractionDigits: 4)
    }
}
