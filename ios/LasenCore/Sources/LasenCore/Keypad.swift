import Foundation

/// The counting keypad (spec §10.2): digits, decimal, ⌫, ¼ ½ ¾ and a pack row.
/// Pure state, so every key press is unit-tested.
public struct KeypadState: Equatable, Sendable {
    /// What has been typed, with "." as the decimal separator (shown in the phone's format).
    public private(set) var typed: String = ""
    /// Whole packs added with the pack row's − / +.
    public private(set) var packCount: Int = 0
    /// The pack size in the item's unit, e.g. carton = 10 kg. Nil when the item has no packs.
    public var packSize: Qty?

    public static let maxWholeDigits = 6
    public static let maxDecimals = 3

    public init(packSize: Qty? = nil) {
        self.packSize = packSize
    }

    public var hasInput: Bool { !typed.isEmpty || packCount > 0 }

    public mutating func digit(_ d: Int) {
        guard (0...9).contains(d) else { return }
        let parts = typed.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count == 2 {
            guard parts[1].count < Self.maxDecimals else { return }
        } else {
            guard typed.count < Self.maxWholeDigits else { return }
            if typed == "0" { typed = "" }   // no leading zeros: "0" then "5" → "5"
        }
        typed.append(String(d))
    }

    public mutating func decimal() {
        guard !typed.contains(".") else { return }
        typed = typed.isEmpty ? "0." : typed + "."
    }

    public mutating func backspace() {
        if !typed.isEmpty { typed.removeLast() }
        if typed == "0" { typed = "" }
    }

    /// ¼ ½ ¾: sets the fraction on the whole number typed ("2" → 2.25, "2.5" then ¾ → 2.75).
    public mutating func fraction(_ quarters: Int) {
        guard (1...3).contains(quarters) else { return }
        let whole = typed.split(separator: ".", omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let w = whole.isEmpty ? "0" : whole
        typed = w + [".25", ".5", ".75"][quarters - 1]
    }

    public mutating func addPack() { if packSize != nil { packCount += 1 } }
    public mutating func removePack() { packCount = max(0, packCount - 1) }

    public mutating func clear() {
        typed = ""
        packCount = 0
    }

    /// The loose amount typed (not counting packs).
    public var loose: Qty? { typed.isEmpty ? nil : QtyInput.parse(typed) }

    /// The value to save: packs × size + loose. Nil when nothing was entered.
    public var total: Qty? {
        guard hasInput else { return nil }
        let packs = Qty(Decimal(packCount)) * (packSize ?? .zero)
        return packs + (loose ?? .zero)
    }

    /// What the big display shows while typing, in the phone's format ("2,5").
    public func display(locale: Locale = .current) -> String {
        guard !typed.isEmpty else { return packCount > 0 ? "0" : "–" }
        let sep = locale.decimalSeparator ?? "."
        return typed.replacingOccurrences(of: ".", with: sep)
    }

    /// "2 carton + 3 kg = 23 kg". Nil without packs.
    public func sumLine(packName: String, unit: String, locale: Locale = .current) -> String? {
        guard packCount > 0, let total else { return nil }
        let looseText = loose.map { " + \($0.formatted(locale: locale)) \(unit)" } ?? ""
        return "\(packCount) \(packName)\(looseText) = \(total.formatted(locale: locale)) \(unit)"
    }
}
