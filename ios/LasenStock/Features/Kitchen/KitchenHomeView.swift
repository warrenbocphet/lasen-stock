import SwiftUI
import LasenCore

/// Kitchen tab: Recipes / Items. Milestone 1 is read-only; editing arrives in milestones 2 and 5.
struct KitchenHomeView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(SessionStore.self) private var session
    @SceneStorage("kitchen.mode") private var mode: Mode = .recipes
    @State private var query = ""
    @State private var reordering = false

    enum Mode: String, CaseIterable, Identifiable {
        case recipes, items
        var id: String { rawValue }
        var title: String { self == .recipes ? "Recipes" : "Items" }
    }

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: "Kitchen") {
                        if mode == .items && session.permissions.canEditItems {
                            Button("Reorder") { reordering = true }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.app)
                                .frame(minHeight: 44)
                        }
                    }
                    Picker("Kitchen", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    SectionSwitch(selection: $router.section,
                                  counts: mode == .items ? [.foh: store.itemCount(in: .foh), .boh: store.itemCount(in: .boh)] : nil)
                    SearchField(text: $query, prompt: mode == .recipes ? "Search recipes" : "Search (also 'ớt', 'hành'…)")

                    switch mode {
                    case .items: ItemsSetupView(section: router.section, query: query)
                    case .recipes: recipeList
                    }
                }
                .screenPadding()
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $reordering) { ReorderView(section: router.section) }
            #if DEBUG
            .onAppear {
                if let m = ProcessInfo.processInfo.environment["LASEN_TEST_KITCHEN"].flatMap(Mode.init(rawValue:)) { mode = m }
            }
            #endif
        }
    }

    @ViewBuilder
    private var recipeList: some View {
        let recipes = store.recipes(in: router.section, matching: query)
        if !store.isLoaded {
            SkeletonRows(count: 4)
        } else if recipes.isEmpty {
            EmptyStateView(systemImage: "book.closed", title: query.isEmpty ? "No recipes yet" : "Nothing found",
                           message: query.isEmpty ? "Recipes for \(router.section.code) will show here." : "No recipe matches “\(query)”.")
        } else {
            VStack(spacing: 0) {
                ForEach(Array(recipes.enumerated()), id: \.element.id) { index, recipe in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(recipe.name).font(.headline).foregroundStyle(Theme.ink)
                        Text(recipeSubtitle(recipe))
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .overlay(alignment: .top) {
                        if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .card()
        }
    }

    private func recipeSubtitle(_ r: Recipe) -> String {
        var s = "\(r.ingredientList.count) ingredients"
        if let qty = r.yieldQty, let item = store.item(r.yieldItemId) {
            s += " · 1 batch = \(qty.formatted()) \(item.unit) \(item.name)"
            if r.yieldIsEstimate == true { s += " (est.)" }
        }
        return s
    }
}
