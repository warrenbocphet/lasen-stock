import Foundation

// Invoices (spec §8, §10.6).

public enum InvoiceStatus: String, Codable, Sendable {
    /// Saved on the phone, pages not uploaded yet (offline).
    case uploading
    case queued
    case reading
    case ready
    case confirmed
    case savedOnly = "saved_only"
    case failed
    case undone

    /// The badge in the list.
    public var label: String {
        switch self {
        case .uploading: "Waiting to send"
        case .queued, .reading: "Reading…"
        case .ready: "Ready to check"
        case .confirmed: "Confirmed"
        case .savedOnly: "Saved only"
        case .failed: "Couldn't read"
        case .undone: "Undone"
        }
    }
}

public enum InvoiceLineType: String, Codable, Sendable {
    case product, freight, tax, discount, other
}

public enum LineResolution: String, Codable, Sendable {
    /// Matched to an item.
    case matched
    /// A product line nobody has decided on yet.
    case pending
    /// Deliberately left out.
    case ignored
    /// Freight, tax, discount: nothing to decide.
    case none
}

/// One reviewed line, reduced to what the rules need.
public struct ReviewLine: Hashable, Sendable {
    public var index: Int
    public var type: InvoiceLineType
    public var itemId: String?
    public var resolution: LineResolution
    public var qty: Qty?

    public init(index: Int, type: InvoiceLineType, itemId: String?, resolution: LineResolution, qty: Qty?) {
        self.index = index
        self.type = type
        self.itemId = itemId
        self.resolution = resolution
        self.qty = qty
    }

    /// Product lines need a decision before Confirm (spec §8, §10.6).
    public var needsChoice: Bool {
        guard type == .product else { return false }
        switch resolution {
        case .pending: return true
        case .matched: return itemId == nil || (qty ?? .zero) <= .zero
        case .ignored, .none: return false
        }
    }

    /// Adds stock when confirmed.
    public var delivers: Bool {
        type == .product && resolution == .matched && itemId != nil && (qty ?? .zero) > .zero
    }
}

public enum InvoiceReview {
    public static func linesNeedingChoice(_ lines: [ReviewLine]) -> Int {
        lines.filter(\.needsChoice).count
    }

    public static func canConfirm(_ lines: [ReviewLine]) -> Bool {
        linesNeedingChoice(lines) == 0 && lines.contains(where: \.delivers)
    }

    /// Quantities to add to opening stock, one per line (an item can appear on two lines).
    public static func deliveries(_ lines: [ReviewLine]) -> [(index: Int, itemId: String, qty: Qty)] {
        lines.filter(\.delivers).map { ($0.index, $0.itemId!, $0.qty!) }
    }

    /// The hint above the Confirm button.
    public static func hint(_ lines: [ReviewLine], deliveryDate: LocalDate, priceUpdates: Int?) -> String {
        let n = linesNeedingChoice(lines)
        if n > 0 {
            return "\(n) \(n == 1 ? "line needs" : "lines need") a choice: match, add as new, or ignore"
        }
        var s = "Adds quantities to \(deliveryDate.short) opening"
        if let p = priceUpdates, p > 0 { s += " and updates \(p) \(p == 1 ? "price" : "prices")" }
        return s
    }

    /// "Confirm 8 lines"
    public static func confirmTitle(_ lines: [ReviewLine]) -> String {
        let n = lines.filter(\.delivers).count
        return "Confirm \(n) \(n == 1 ? "line" : "lines")"
    }
}

public enum PriceText {
    /// "Now $8.20 → $9.00 /kg (+9.8%)"; "New price $9.00 /kg" when there was none.
    public static func change(current: Qty?, new: Qty, unit: String, pct: Double?) -> String {
        let newText = "\(new.money()) /\(unit)"
        guard let current else { return "New price \(newText)" }
        let pctText = pct.map { String(format: " (%@%.1f%%)", $0 > 0 ? "+" : "", $0) } ?? ""
        return "Now \(current.money()) → \(newText)\(pctText)"
    }

    /// Above the store-wide threshold (spec C8): highlighted.
    public static func isAlert(pct: Double?, threshold: Double) -> Bool {
        guard let pct else { return false }
        return abs(pct) > threshold
    }
}

public enum InvoiceText {
    /// Must match the server's `normaliseRawText` exactly (same test vectors on both sides):
    /// lowercase, letters and digits only, drop pure numbers and single characters.
    public static func normalise(_ s: String) -> String {
        let lowered = s.lowercased()
        var tokens: [String] = []
        var current = ""
        for ch in lowered {
            if ch.isLetter || ch.isNumber {
                current.append(ch)
            } else if !current.isEmpty {
                tokens.append(current)
                current = ""
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens.filter { $0.count > 1 && !$0.allSatisfy(\.isNumber) }.joined(separator: " ")
    }

    /// Document id for a learned match: "{supplier}_{normalised text with underscores}".
    public static func matchId(supplierId: String, rawText: String) -> String? {
        let n = normalise(rawText)
        guard !n.isEmpty else { return nil }
        return String("\(supplierId)_\(n.replacingOccurrences(of: " ", with: "_"))".prefix(400))
    }
}
