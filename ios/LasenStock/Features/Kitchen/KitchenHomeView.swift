import SwiftUI
import LasenCore

/// Kitchen tab: Recipes / Items (SPEC §10.7, §10.8).
struct KitchenHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(AppRouter.self) private var router
    @SceneStorage("kitchen.mode") private var mode: Mode = .recipes
    @State private var query = ""
    @State private var reordering = false
    @State private var addingRecipe = false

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
                        if session.permissions.canEditItems {
                            HStack(spacing: 14) {
                                Button("Reorder") { reordering = true }
                                    .font(.subheadline.weight(.semibold))
                                if mode == .recipes {
                                    Button { addingRecipe = true } label: {
                                        Image(systemName: "plus").font(.title3.weight(.semibold))
                                    }
                                    .accessibilityLabel("Add recipe")
                                }
                            }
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
                    case .recipes: RecipesListView(section: router.section, query: query)
                    }
                }
                .screenPadding()
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $reordering) {
                if mode == .items { ReorderView(section: router.section) } else { ReorderRecipesView(section: router.section) }
            }
            .sheet(isPresented: $addingRecipe) { RecipeEditorView(recipe: nil, section: router.section) }
            #if DEBUG
            .onAppear {
                if let m = ProcessInfo.processInfo.environment["LASEN_TEST_KITCHEN"].flatMap(Mode.init(rawValue:)) { mode = m }
            }
            #endif
        }
    }
}
