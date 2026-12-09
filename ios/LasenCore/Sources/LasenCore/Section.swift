import Foundation

/// FOH (Floor · Bar) or BOH (Kitchen · Storeroom).
public enum StockSection: String, Codable, Sendable, CaseIterable, Identifiable {
    case foh
    case boh

    public var id: String { rawValue }

    /// "FOH" / "BOH"
    public var code: String { rawValue.uppercased() }

    /// Accepts "foh"/"boh" and the old web app's "FOH"/"BOH", so imported data never drops out of lists.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let s = StockSection(rawValue: raw.lowercased()) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown section \(raw)"))
        }
        self = s
    }

    /// "Floor · Bar" / "Kitchen · Storeroom"
    public var subtitle: String {
        switch self {
        case .foh: "Floor · Bar"
        case .boh: "Kitchen · Storeroom"
        }
    }
}

/// Stepper rules (spec §10.2, §12).
public enum StepRule {
    /// 0.5 for kg and L, 1 for everything else.
    public static func step(forUnit unit: String) -> Qty {
        switch unit.lowercased() {
        case "kg", "l": Qty("0.5")!
        default: 1
        }
    }

    /// The value after tapping − or +.
    /// − on an item not counted yet starts from the expected value; + starts from 0.
    /// Never below 0.
    public static func next(current: Qty?, expected: Qty?, unit: String, up: Bool) -> Qty {
        let step = step(forUnit: unit)
        if up {
            return (current ?? .zero) + step
        }
        let base = current ?? expected ?? .zero
        return (base - step).clampedAtZero()
    }
}
