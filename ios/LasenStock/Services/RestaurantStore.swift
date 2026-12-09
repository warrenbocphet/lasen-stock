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
    /// Prep issues not resolved yet (Owner day status, issues list).
    private(set) var openIssues: [PrepIssueDoc] = []
    /// False until the first items snapshot arrives (shows skeleton rows meanwhile).
    private(set) var isLoaded = false

    @ObservationIgnored private var listeners: [ListenerRegistration] = []

    init(restaurantId: String) {
        self.restaurantId = restaurantId
    }

    var ref: DocumentReference { Backend.db.collection("restaurants").document(restaurantId) }

    func start() {
        listen("categories") { [weak self] (v: [Category]) in self?.receive(categories: v) }
        listen("items") { [weak self] (v: [Item]) in self?.receive(items: v) }
        listen("suppliers") { [weak self] (v: [Supplier]) in self?.receive(suppliers: v) }
        listen("recipes") { [weak self] (v: [Recipe]) in self?.receive(recipes: v) }
        listen("members") { [weak self] (v: [Member]) in self?.receive(members: v) }
        let issues = ref.collection("prepIssues").whereField("resolvedAt", isEqualTo: NSNull())
            .addSnapshotListener { [weak self] snap, _ in
                let v = snap?.documents.compactMap { try? $0.data(as: PrepIssueDoc.self) } ?? []
                Task { @MainActor in self?.receive(issues: v) }
            }
        listeners.append(issues)
    }

    func receive(issues: [PrepIssueDoc]) {
        openIssues = issues.sorted { ($0.raisedAt ?? .distantPast) > ($1.raisedAt ?? .distantPast) }
    }

    /// All recipes as the rules see them.
    var recipeBook: RecipeBook { RecipeBook(recipes.map(\.spec)) }

    func recipe(_ id: String?) -> Recipe? {
        guard let id else { return nil }
        return recipes.first { $0.id == id }
    }

    func otherRecipeNames(in section: StockSection, excluding id: String?) -> [String] {
        recipes.filter { $0.section == section && $0.id != id }.map(\.name)
    }

    // MARK: - Incoming data (from listeners; tests call these directly)

    func receive(categories: [Category]) { self.categories = categories.filter { $0.deletedAt == nil } }

    /// Soft-deleted items are kept in the database for history but never shown.
    func receive(items: [Item]) {
        self.items = items.filter { $0.deletedAt == nil }
        isLoaded = true
    }

    func receive(suppliers: [Supplier]) { self.suppliers = suppliers.filter { $0.deletedAt == nil } }
    func receive(recipes: [Recipe]) { self.recipes = recipes.filter { $0.deletedAt == nil } }
    func receive(members: [Member]) { self.members = members }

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

    /// Suppliers in the owner's order.
    var sortedSuppliers: [Supplier] {
        suppliers.sorted { ownerOrder($0, $1, order: \.sortOrder, name: \.name) }
    }

    func items(supplier id: String?) -> [Item] {
        items.filter { $0.supplierId == id }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func items(inCategory id: String?) -> [Item] {
        items.filter { $0.categoryId == id }.sorted { ownerOrder($0, $1, order: \.sortOrder, name: \.name) }
    }

    func category(_ id: String?) -> Category? {
        guard let id else { return nil }
        return categories.first { $0.id == id }
    }

    /// Names of the other items in a section, for the duplicate-name check.
    func otherItemNames(in section: StockSection, excluding id: String?) -> [String] {
        items.filter { $0.section == section && $0.id != id }.map(\.name)
    }

    func itemCount(in section: StockSection) -> Int {
        items.filter { $0.section == section }.count
    }

    func recipes(in section: StockSection, matching query: String = "") -> [Recipe] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return recipes.filter { $0.section == section && TextSearch.matches(query: q, name: $0.name) }
            .sorted { ownerOrder($0, $1, order: \.sortOrder, name: \.name) }
    }

    func supplier(_ id: String?) -> Supplier? {
        guard let id else { return nil }
        return suppliers.first { $0.id == id }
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
