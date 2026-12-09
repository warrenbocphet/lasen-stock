import Foundation

/// Roles are data, so a Manager role can be added later by adding a case here
/// and answering each question in `Permissions` for it (spec §2, §4).
public enum Role: String, Codable, Sendable, CaseIterable {
    case staff
    case owner

    public var label: String {
        switch self {
        case .staff: "Staff"
        case .owner: "Owner"
        }
    }
}

public enum MemberStatus: String, Codable, Sendable, CaseIterable {
    case invited
    case active
    case removed

    public var label: String {
        switch self {
        case .invited: "Invited"
        case .active: "Active"
        case .removed: "Removed"
        }
    }
}

/// The one place that answers "can this person do X?".
/// Screens ask this; they never check the role directly.
/// The server enforces the same rules (Firestore security rules), so hiding UI is not the only guard.
public struct Permissions: Sendable, Equatable {
    public let role: Role
    /// A kitchen phone or iPad in shared device mode, unlocked with a PIN (spec §10.12).
    public let isSharedDevice: Bool

    public init(role: Role, isSharedDevice: Bool = false) {
        self.role = role
        self.isSharedDevice = isSharedDevice
    }

    private var isOwnerOnOwnDevice: Bool { role == .owner && !isSharedDevice }

    /// Any price, cost, sales figure or %. Staff never see these.
    public var canSeeMoney: Bool { isOwnerOnOwnDevice }
    public var canSeeCostTab: Bool { isOwnerOnOwnDevice }
    public var canSeeOwnerDayStatus: Bool { isOwnerOnOwnDevice }
    public var canConfirmPriceUpdates: Bool { isOwnerOnOwnDevice }
    public var canUndoInvoice: Bool { isOwnerOnOwnDevice }
    public var canResolvePrepIssues: Bool { isOwnerOnOwnDevice }
    public var canManageStaff: Bool { isOwnerOnOwnDevice }
    /// Trading day start, price alert %, Square, shared device mode.
    public var canEditRestaurantSettings: Bool { isOwnerOnOwnDevice }

    /// Today anyone can edit Items, Recipes and Suppliers.
    /// To lock editing to the Owner later, change this one line to `role == .owner`.
    public var canEditItems: Bool { true }

    /// Counting, Mark low, Order list, Prep, scanning invoices and confirming quantities: everyone.
    public var canCount: Bool { true }
    public var canScanInvoices: Bool { true }
}
