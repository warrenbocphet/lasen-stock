import Foundation
import Observation
import FirebaseFirestore
import LasenCore

/// Live, offline-capable copies of the restaurant's shared data.
/// Firestore keeps them in the phone's cache, so lists show instantly and work offline.
@MainActor
@Observable
final class RestaurantStore {
    let restaurantId: String

    private(set) var categories: [Category] = []
    private(set) var items: [Item] = []
    private(set) var suppliers: [Supplier] = []
    private(set) var recipes: [Recipe] = []
    private(set) var members: [Member] = []
    /// False until the first items snapshot arrives (shows skeleton rows meanwhile).
    private(set) var isLoaded = false

    @ObservationIgnored private var listeners: [ListenerRegistration] = []

    init(restaurantId: String) {
        self.restaurantId = restaurantId
    }

    var ref: DocumentReference { Backend.db.collection("restaurants").document(restaurantId) }

    func start() {
        listen("categories") { [weak self] (v: [Category]) in self?.categories = v }
        listen("items") { [weak self] (v: [Item]) in
            self?.items = v.filter { $0.deletedAt == nil }
            self?.isLoaded = true
        }
        listen("suppliers") { [weak self] (v: [Supplier]) in self?.suppliers = v }
        listen("recipes") { [weak self] (v: [Recipe]) in self?.recipes = v }
        listen("members") { [weak self] (v: [Member]) in self?.members = v }
    }

    func stop() {
        listeners.forEach { $0.remove() }
        listeners = []
    }

    private func listen<T: Decodable>(_ collection: String, apply: @escaping @MainActor ([T]) -> Void) {
        let reg = ref.collection(collection).addSnapshotListener { snap, error in
            guard let snap else {
                if let error { print("Listener \(collection) failed: \(error.localizedDescription)") }
                return
            }
            let values = snap.documents.compactMap { doc -> T? in
                do { return try doc.data(as: T.self) } catch {
                    print("Skipping \(collection)/\(doc.documentID): \(error)")
                    return nil
                }
            }
            Task { @MainActor in apply(values) }
        }
        listeners.append(reg)
    }

    // MARK: - Lookups (owner order everywhere, spec §5)

    func categories(in section: StockSection) -> [Category] {
        categories.filter { $0.section == section }
            .sorted { ownerOrder($0, $1, order: \.sortOrder, name: \.name) }
    }

    func items(in category: Category, matching query: String = "") -> [Item] {
        items.filter { $0.categoryId == category.id && $0.matches(query) }
            .sorted { ownerOrder($0, $1, order: \.sortOrder, name: \.name) }
    }

    func itemCount(in section: StockSection) -> Int {
        items.filter { $0.section == section }.count
    }

    func recipes(in section: StockSection, matching query: String = "") -> [Recipe] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return recipes.filter { $0.section == section && (q.isEmpty || $0.name.localizedStandardContains(q)) }
            .sorted { ownerOrder($0, $1, order: \.sortOrder, name: \.name) }
    }

    func item(_ id: String?) -> Item? {
        guard let id else { return nil }
        return items.first { $0.id == id }
    }

    func member(_ uid: String?) -> Member? {
        guard let uid else { return nil }
        return members.first { $0.id == uid }
    }
}
