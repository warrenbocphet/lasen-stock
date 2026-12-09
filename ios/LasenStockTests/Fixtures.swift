import Foundation
import FirebaseFirestore
import LasenCore
@testable import LasenStock

/// Small builders so tests read like the data they describe.
enum Fixture {
    static func item(_ id: String, _ name: String, section: StockSection = .boh, category: String = "cat_veg",
                     unit: String = "kg", par: Qty? = nil, counted: Bool? = nil, supplier: String? = nil,
                     alsoCalled: [String]? = nil, order: Int = 0, deleted: Bool = false) -> Item {
        Item(id: id, section: section, categoryId: category, name: name, unit: unit, par: par,
             countStock: counted, supplierId: supplier, photoPath: nil, alsoCalled: alsoCalled, packs: nil,
             isNew: nil, sortOrder: order, deletedAt: deleted ? Date() : nil)
    }

    static func category(_ id: String, _ name: String, section: StockSection = .boh, order: Int = 0) -> LasenStock.Category {
        LasenStock.Category(id: id, section: section, name: name, sortOrder: order, isPackaging: nil)
    }

    static func recipe(_ id: String, _ name: String, section: StockSection = .boh, order: Int = 0, deleted: Bool = false) -> Recipe {
        Recipe(id: id, section: section, name: name, notes: nil, yieldItemId: nil, yieldQty: nil,
               yieldIsEstimate: nil, isDish: nil, sortOrder: order, ingredients: nil, deletedAt: deleted ? Date() : nil)
    }

    static func supplier(_ id: String, _ name: String, order: Int = 0) -> Supplier {
        Supplier(id: id, name: name, contact: nil, orderChannel: nil, cutoffMinutes: nil, cutoffDays: nil, sortOrder: order)
    }

    /// Decodes a Firestore-shaped dictionary the same way the app's listeners do.
    static func decode<T: Decodable>(_ type: T.Type, _ data: [String: Any], id: String = "doc1") throws -> T {
        let ref = Firestore.firestore().collection("test").document(id)
        return try Firestore.Decoder().decode(T.self, from: stored(data), in: ref)
    }

    /// What Firestore hands back after saving: Dates become Timestamps (also inside maps and arrays).
    static func stored(_ value: Any) -> Any {
        switch value {
        case let d as Date: return Timestamp(date: d)
        case let m as [String: Any]: return m.mapValues { stored($0) }
        case let a as [Any]: return a.map { stored($0) }
        default: return value
        }
    }

    /// A UserDefaults that starts empty for each test.
    static func freshDefaults() -> UserDefaults {
        let name = "test.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }
}

/// Waits (up to `timeout`) for something set by an async hop, e.g. `Task { @MainActor in … }`.
@MainActor
func waitUntil(timeout: Duration = .seconds(2), _ condition: () -> Bool) async -> Bool {
    let clock = ContinuousClock()
    let end = clock.now.advanced(by: timeout)
    while clock.now < end {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}
