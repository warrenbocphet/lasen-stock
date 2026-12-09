import Foundation

/// Search used by every list screen (spec §10: also searches "Also called" names).
public enum TextSearch {
    /// True when `query` is empty, or found in `name` or any of `otherNames`,
    /// ignoring case and Vietnamese accents ("ot" finds "ớt", "HANH" finds "hành").
    public static func matches(query: String, name: String, otherNames: [String] = []) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }
        return contains(name, q) || otherNames.contains { contains($0, q) }
    }

    private static func contains(_ text: String, _ query: String) -> Bool {
        fold(text).range(of: fold(query), options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) != nil
    }

    /// "đ" is its own letter, not "d" with an accent, so accent-folding alone misses it.
    /// Staff typing without Vietnamese keyboard type "d" for "đ".
    static func fold(_ s: String) -> String {
        s.replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "D")
    }
}

/// The owner's order (set by dragging in Items) drives every list (spec §5).
/// Sort by `sortOrder`, then by name, so ties and new items still come out stable and readable.
public enum OwnerOrder {
    public static func inIncreasingOrder(_ a: (order: Int, name: String), _ b: (order: Int, name: String)) -> Bool {
        if a.order != b.order { return a.order < b.order }
        let byName = a.name.localizedStandardCompare(b.name)
        if byName != .orderedSame { return byName == .orderedAscending }
        return false
    }
}
