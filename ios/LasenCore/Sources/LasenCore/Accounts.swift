import Foundation

// Staff accounts, PINs and shared devices (spec §4 guardrails, §10.10–§10.12).
// The server enforces the same rules (firebase/functions/src/accounts/rules.ts).

public struct MemberSummary: Hashable, Sendable {
    public var id: String
    public var name: String
    public var role: Role
    public var status: MemberStatus

    public init(id: String, name: String, role: Role, status: MemberStatus) {
        self.id = id
        self.name = name
        self.role = role
        self.status = status
    }
}

public enum StaffGuard {
    static func activeOwners(_ members: [MemberSummary]) -> [MemberSummary] {
        members.filter { $0.role == .owner && $0.status == .active }
    }

    /// Why this person can't be removed, or nil if they can.
    public static func removeBlocked(target: MemberSummary, me: String, members: [MemberSummary]) -> String? {
        if target.id == me { return "You can't remove yourself, and there must always be at least one Owner." }
        if target.role == .owner && target.status == .active && activeOwners(members).count <= 1 {
            return "There must always be at least one Owner."
        }
        return nil
    }

    /// Why the role can't change, or nil if it can.
    public static func roleChangeBlocked(target: MemberSummary, to role: Role, members: [MemberSummary]) -> String? {
        guard target.role == .owner, role != .owner, target.status == .active else { return nil }
        return activeOwners(members).count <= 1 ? "There must always be at least one Owner. Make someone else an Owner first." : nil
    }

    /// The last Owner can't delete their account (spec §10.10).
    public static func deleteBlocked(me: MemberSummary, members: [MemberSummary]) -> String? {
        guard me.role == .owner, me.status == .active, activeOwners(members).count <= 1 else { return nil }
        return "You are the only Owner. Make someone else an Owner first."
    }

    /// Owners first, then Active, Invited, Removed; by name.
    public static func sorted(_ members: [MemberSummary]) -> [MemberSummary] {
        func statusRank(_ s: MemberStatus) -> Int { [.active: 0, .invited: 1, .removed: 2][s] ?? 3 }
        return members.sorted {
            if $0.role != $1.role { return $0.role == .owner }
            if $0.status != $1.status { return statusRank($0.status) < statusRank($1.status) }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

public enum EmailAddress {
    public static func isValid(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespaces)
        let parts = t.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !t.contains(" ") else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }
}

public enum PinRules {
    public enum Problem: Hashable, Sendable {
        case notFourDigits
        case tooSimple

        public var message: String {
            switch self {
            case .notFourDigits: "Use exactly 4 digits."
            case .tooSimple: "Too easy to guess. Avoid 1111 or 1234."
            }
        }
    }

    public static func problem(_ pin: String) -> Problem? {
        guard pin.count == 4, pin.allSatisfy({ $0.isASCII && $0.isNumber }) else { return .notFourDigits }
        let d = pin.compactMap(\.wholeNumberValue)
        if Set(d).count == 1 { return .tooSimple }
        let steps = zip(d, d.dropFirst()).map { $1 - $0 }
        if steps.allSatisfy({ $0 == 1 }) || steps.allSatisfy({ $0 == -1 }) { return .tooSimple }
        return nil
    }
}

public enum AutoLock {
    /// Shared devices lock after 3 minutes without a tap (spec §10.12).
    public static let timeout: TimeInterval = 180

    public static func remaining(lastActivity: Date, now: Date, timeout: TimeInterval = timeout) -> TimeInterval {
        max(0, timeout - now.timeIntervalSince(lastActivity))
    }

    /// "2:41"
    public static func label(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
