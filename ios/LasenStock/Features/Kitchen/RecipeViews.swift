import SwiftUI
import LasenCore

/// Kitchen › Recipes list (SPEC §10.7): owner order, search, add.
struct RecipesListView: View {
    @Environment(RestaurantStore.self) private var store
    let section: StockSection
    let query: String

    var body: some View {
        let recipes = store.recipes(in: section, matching: query)
        if !store.isLoaded {
            SkeletonRows(count: 4)
        } else if recipes.isEmpty {
            EmptyStateView(systemImage: "book.closed", title: query.isEmpty ? "No recipes yet" : "Nothing found",
                           message: query.isEmpty ? "Tap + to add the first \(section.code) recipe." : "No recipe matches “\(query)”.")
        } else {
            VStack(spacing: 0) {
                ForEach(Array(recipes.enumerated()), id: \.element.id) { index, recipe in
                    NavigationLink {
                        RecipeDetailView(recipeId: recipe.id ?? "")
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(recipe.name).font(.headline).foregroundStyle(Theme.ink)
                                Text(RecipeText.subtitle(recipe, store: store))
                                    .font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .top) { if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) } }
                }
            }
            .card()
        }
    }
}

@MainActor
enum RecipeText {
    /// "10 ingredients · 1 batch = 49 portion Beef stock (est.)"
    static func subtitle(_ r: Recipe, store: RestaurantStore) -> String {
        var s = "\(r.ingredientList.count) ingredients"
        if let y = yieldText(r, store: store, batches: 1) { s += " · 1 batch = \(y)" }
        return s
    }

    /// "49 portion Beef stock (est.)"
    static func yieldText(_ r: Recipe, store: RestaurantStore, batches: Qty) -> String? {
        guard let qty = r.yieldQty, let item = store.item(r.yieldItemId) else { return nil }
        return "\((qty * batches).formatted()) \(item.unit) \(item.name)" + (r.yieldIsEstimate == true ? " (est.)" : "")
    }
}

/// Recipe detail (SPEC §10.7): makes, notes, How many can I make, ingredients for 1 and N batches.
struct RecipeDetailView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(OrderModel.self) private var orders
    let recipeId: String

    @State private var batches: Qty = 1
    @State private var editing = false
    @State private var haveText = ""
    @State private var haveItemId: String?

    private var recipe: Recipe? { store.recipe(recipeId) }
    private var day: DayCounts? { orders.todayBook?.day }
    private func onHand(_ id: String) -> Qty? { day?.onHand(id) }

    var body: some View {
        ScrollView {
            if let recipe {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(recipe.section.code) · Recipe")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.section(recipe.section))
                        Text(recipe.name).font(.title.bold()).foregroundStyle(Theme.ink)
                        if let y = RecipeText.yieldText(recipe, store: store, batches: 1) {
                            Text("1 batch makes \(Text(y).bold())").font(.subheadline).foregroundStyle(Theme.ink)
                        }
                    }
                    if let notes = recipe.notes, !notes.isEmpty {
                        Text(notes).font(.subheadline).foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12).card()
                    }
                    howManyCard(recipe)
                    ingredientsTable(recipe)
                }
                .screenPadding()
                .padding(.vertical, 12)
            } else {
                EmptyStateView(systemImage: "book.closed", title: "Recipe not found", message: "It may have been deleted.")
            }
        }
        .background(Theme.bg)
        .navigationTitle(recipe?.name ?? "Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if session.permissions.canEditItems, recipe != nil {
                ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = true } }
            }
        }
        .sheet(isPresented: $editing) {
            if let recipe { RecipeEditorView(recipe: recipe, section: recipe.section) }
        }
    }

    // MARK: How many can I make

    private func howManyCard(_ recipe: Recipe) -> some View {
        let book = store.recipeBook
        let possible = book.batchesPossible(recipeId, onHand: onHand)
        return VStack(alignment: .leading, spacing: 10) {
            Text("How many can I make?").font(.headline).foregroundStyle(Theme.ink)
            if let p = possible {
                Text("\(Text("\(p.batches.formatted()) \(p.batches == 1 ? "batch" : "batch")").bold()) · limited by \(store.item(p.limitingItemId)?.name ?? "—")")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                if !p.uncounted.isEmpty {
                    Text("No count today for \(p.uncounted.compactMap { store.item($0)?.name }.joined(separator: ", ")).")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
            } else {
                Text("Add ingredients to see this.").font(.footnote).foregroundStyle(Theme.muted)
            }
            Divider().overlay(Theme.line)
            HStack(spacing: 6) {
                Text("I have").font(.subheadline)
                TextField("2.5", text: $haveText)
                    .keyboardType(.decimalPad)
                    .frame(width: 64)
                    .padding(6)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 8))
                Picker("Ingredient", selection: $haveItemId) {
                    Text("Choose…").tag(String?.none)
                    ForEach(recipe.ingredientList, id: \.itemId) { ing in
                        Text(store.item(ing.itemId).map { "\($0.unit) \($0.name)" } ?? ing.itemId).tag(String?.some(ing.itemId))
                    }
                }
                .pickerStyle(.menu)
                .lineLimit(1)
            }
            if let id = haveItemId, let amount = QtyInput.parse(haveText),
               let b = book.batches(recipeId, ifIHave: amount, of: id) {
                Text("That makes \(Text("\(b.formatted()) batch").bold())\(RecipeText.yieldText(recipe, store: store, batches: b).map { " (\($0))" } ?? "").")
                    .font(.subheadline)
                ForEach(book.scaled(recipeId, batches: b).filter { $0.itemId != id }, id: \.itemId) { need in
                    let have = onHand(need.itemId)
                    let enough = (have ?? .zero) >= need.qty
                    HStack {
                        Text(store.item(need.itemId)?.name ?? need.itemId)
                        Spacer()
                        Text("\(need.qty.formatted()) \(store.item(need.itemId)?.unit ?? "")")
                            .monospacedDigit()
                            .foregroundStyle(have == nil ? Theme.muted : (enough ? Theme.ok : Theme.bad))
                    }
                    .font(.footnote)
                }
            }
        }
        .padding(14)
        .card()
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.app, lineWidth: 1.5))
    }

    // MARK: Ingredients

    private func ingredientsTable(_ recipe: Recipe) -> some View {
        let book = store.recipeBook
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Ingredients").font(.headline)
                Spacer()
                BatchStepper(value: $batches)
            }
            .padding(14)
            HStack {
                Text("").frame(maxWidth: .infinity, alignment: .leading)
                Text("for 1 batch").frame(width: 84, alignment: .trailing)
                Text("for \(batches.formatted())").frame(width: 84, alignment: .trailing)
            }
            .font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
            .padding(.horizontal, 14).padding(.bottom, 4)
            ForEach(recipe.ingredientList, id: \.itemId) { ing in
                let item = store.item(ing.itemId)
                let need = ing.qty * batches
                let have = onHand(ing.itemId)
                Divider().overlay(Theme.line)
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item?.name ?? "Deleted item").font(.subheadline.weight(.semibold))
                        if let maker = book.producer(of: ing.itemId) {
                            Text("made by \(maker.name)").font(.caption).foregroundStyle(Theme.section(recipe.section))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(ing.qty.formatted()) \(item?.unit ?? "")").frame(width: 84, alignment: .trailing)
                    Text("\(need.formatted()) \(item?.unit ?? "")")
                        .frame(width: 84, alignment: .trailing)
                        .foregroundStyle(have == nil ? Theme.ink : ((have ?? .zero) >= need ? Theme.ok : Theme.bad))
                }
                .font(.subheadline)
                .monospacedDigit()
                .padding(.horizontal, 14).padding(.vertical, 9)
            }
        }
        .card()
    }
}

/// − [1.5] + for batches, step 0.5, never below 0.
struct BatchStepper: View {
    @Binding var value: Qty
    var step: Qty = Qty("0.5")!
    var minimum: Qty = .zero

    var body: some View {
        HStack(spacing: 4) {
            Button {
                value = max(minimum, value - step)
            } label: {
                Image(systemName: "minus").frame(width: 36, height: 36)
                    .foregroundStyle(Theme.app).background(Theme.appSoft, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fewer batches")
            Text(value.formatted())
                .font(.headline).monospacedDigit()
                .frame(minWidth: 40)
            Button {
                value = value + step
            } label: {
                Image(systemName: "plus").frame(width: 36, height: 36)
                    .foregroundStyle(Theme.onApp).background(Theme.app, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More batches")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: value)
    }
}

/// Searchable item list for choosing an ingredient, a yield item, or an invoice match.
struct ItemPickerView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var title = "Choose item"
    var section: StockSection?
    let onPick: (Item) -> Void
    @State private var query = ""

    var body: some View {
        let items = store.items.filter { (section == nil || $0.section == section) && $0.matches(query) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        List(items) { item in
            Button {
                onPick(item)
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading) {
                        Text(item.name).foregroundStyle(Theme.ink)
                        Text("\(item.section.code) · \(store.category(item.categoryId)?.name ?? "") · \(item.unit)")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search (also 'ớt', 'hành'…)")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Add / edit a recipe (SPEC §10.7).
struct RecipeEditorView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe?
    let section: StockSection

    @State private var draft = RecipeDraft()
    @State private var yieldText = ""
    @State private var qtyTexts: [String] = []
    @State private var loaded = false
    @State private var confirmDelete = false
    @State private var triedSave = false

    private var finalDraft: RecipeDraft {
        var d = draft
        d.yieldQty = yieldText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : (QtyInput.parse(yieldText) ?? .zero)
        d.ingredients = zip(draft.ingredients, qtyTexts).map { .init(itemId: $0.itemId, qty: QtyInput.parse($1)) }
        return d
    }

    private var problems: [RecipeProblem] {
        finalDraft.problems(otherNames: store.otherRecipeNames(in: section, excluding: recipe?.id))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Recipe name", text: $draft.name).font(.headline)
                }
                Section {
                    NavigationLink {
                        ItemPickerView(title: "1 batch makes", section: section) { draft.yieldItemId = $0.id }
                    } label: {
                        LabeledContent("Makes", value: store.item(draft.yieldItemId)?.name ?? "Choose…")
                    }
                    HStack {
                        Text("Amount per batch")
                        Spacer()
                        TextField("5", text: $yieldText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 90)
                        Text(store.item(draft.yieldItemId)?.unit ?? "").foregroundStyle(Theme.muted)
                    }
                    Toggle("Estimated amount", isOn: $draft.yieldIsEstimate)
                } header: {
                    Text("1 batch makes")
                } footer: {
                    Text("Recipes that make an item can feed other recipes (a sauce used in a dish).")
                }
                Section("Notes") {
                    TextField("Cook time, water, tips…", text: $draft.notes, axis: .vertical).lineLimit(2...6)
                }
                Section {
                    ForEach(draft.ingredients.indices, id: \.self) { i in
                        HStack {
                            NavigationLink {
                                ItemPickerView(title: "Ingredient") { draft.ingredients[i].itemId = $0.id }
                            } label: {
                                Text(store.item(draft.ingredients[i].itemId)?.name ?? "Choose item…")
                                    .foregroundStyle(draft.ingredients[i].itemId == nil ? Theme.muted : Theme.ink)
                            }
                            TextField("0", text: $qtyTexts[i]).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 64)
                            Text(store.item(draft.ingredients[i].itemId)?.unit ?? "").foregroundStyle(Theme.muted).frame(minWidth: 30, alignment: .leading)
                        }
                    }
                    .onDelete { offsets in
                        draft.ingredients.remove(atOffsets: offsets)
                        qtyTexts.remove(atOffsets: offsets)
                    }
                    Button {
                        draft.ingredients.append(.init(itemId: nil, qty: nil))
                        qtyTexts.append("")
                    } label: { Label("Add ingredient", systemImage: "plus") }
                } header: {
                    Text("Ingredients for 1 batch")
                }
                if triedSave || (!draft.name.isEmpty && loaded), let first = problems.first {
                    Section { Label(first.message, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.bad) }
                }
                if recipe != nil {
                    Section {
                        Button("Delete recipe", role: .destructive) { confirmDelete = true }
                            // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                            .confirmationDialog("Delete \(recipe?.name ?? "recipe")?", isPresented: $confirmDelete, titleVisibility: .visible) {
                                Button("Delete recipe", role: .destructive) {
                                    if let recipe { writer.deleteRecipe(recipe) }
                                    dismiss()
                                }
                            } message: {
                                Text("It disappears from Recipes and Prep. Past prep stays.")
                            }
                    }
                }
            }
            .navigationTitle(recipe == nil ? "New \(section.code) recipe" : "Edit recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let recipe {
                    draft = recipe.draft
                    yieldText = QtyInput.text(recipe.yieldQty)
                    qtyTexts = draft.ingredients.map { QtyInput.text($0.qty) }
                }
            }
        }
    }

    private func save() {
        triedSave = true
        guard problems.isEmpty else { return }
        if let recipe {
            writer.updateRecipe(recipe, finalDraft)
        } else {
            writer.createRecipe(finalDraft, section: section,
                                sortOrder: Reorder.nextSortOrder(after: store.recipes(in: section).map(\.sortOrder)))
        }
        dismiss()
    }
}

/// Drag to reorder recipes; this order is also used in Prep.
struct ReorderRecipesView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let section: StockSection

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.recipes(in: section)) { Text($0.name) }
                        .onMove { from, to in
                            writer.reorderRecipes(Reorder.moving(store.recipes(in: section), fromOffsets: from, toOffset: to))
                        }
                } footer: {
                    Text("Drag to change the order. Prep uses this order, with sauces and stocks first.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reorder recipes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
