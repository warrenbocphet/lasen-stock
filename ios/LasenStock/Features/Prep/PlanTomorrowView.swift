import SwiftUI
import LasenCore

/// Plan for tomorrow (SPEC §6.8, §10.5): closing staff plan the next day's prep.
struct PlanTomorrowView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(PrepModel.self) private var prep
    @Environment(OrderModel.self) private var orders
    let section: StockSection

    @AppStorage("prep.showSubRecipes") private var showSubRecipes = true
    @State private var newTask = ""

    private var date: LocalDate { prep.tomorrowBook?.date ?? prep.today.adding(days: 1) }
    private var plan: [String: Qty] { prep.tomorrowBook?.plan(in: section) ?? [:] }
    private var day: DayCounts? { orders.todayBook?.day }
    private func onHand(_ id: String) -> Qty? { day?.onHand(id) }

    var body: some View {
        let book = store.recipeBook
        VStack(alignment: .leading, spacing: 12) {
            Text("Planning prep for \(Text(date.short).bold()). Opening staff will see this as their to-do.")
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
            if prep.tomorrowBook?.isLoaded != true {
                SkeletonRows(count: 3)
            } else {
                suggestions(book)
                recipesToPrep(book)
                otherTasks
                madeInHouse(book)
                IngredientCheckView(plan: plan, day: day)
            }
        }
    }

    // MARK: Suggested by par level

    @ViewBuilder
    private func suggestions(_ book: RecipeBook) -> some View {
        let all = book.suggestions(section: section, par: { store.item($0)?.parQty ?? .zero }, onHand: onHand)
        let open = all.filter { (plan[$0.recipeId] ?? .zero) < $0.batches }
        if !open.isEmpty {
            card(title: "Suggested by par level", trailing: {
                Button("Add all") { open.forEach { add($0.recipeId, batches: $0.batches) } }
                    .buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
            }) {
                ForEach(open, id: \.recipeId) { s in
                    Divider().overlay(Theme.line)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(store.recipe(s.recipeId)?.name ?? "").font(.subheadline.weight(.semibold))
                            Text("Make \(s.batches.formatted()) batch").font(.footnote).foregroundStyle(Theme.section(section))
                        }
                        Spacer()
                        Button("Add") { add(s.recipeId, batches: s.batches) }
                            .buttonStyle(SmallButtonStyle(background: Theme.appSoft, foreground: Theme.app))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: Recipes to prep

    private func recipesToPrep(_ book: RecipeBook) -> some View {
        let ids = book.prepOrder(store.recipes(in: section).compactMap(\.id))
        let shown = ids.filter { showSubRecipes || !book.isSubRecipe($0) || (plan[$0] ?? .zero) > .zero }
        return card(title: "Recipes to prep", trailing: {
            Toggle("Sauces & stocks", isOn: $showSubRecipes)
                .font(.footnote)
                .fixedSize()
                .tint(Theme.app)
        }) {
            if shown.isEmpty {
                Text("No \(section.code) recipes yet. Add them in Kitchen › Recipes.")
                    .font(.footnote).foregroundStyle(Theme.muted).padding(14)
            }
            ForEach(shown, id: \.self) { rid in
                if let r = store.recipe(rid) {
                    Divider().overlay(Theme.line)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r.name).font(.subheadline.weight(.semibold))
                            if let y = RecipeText.yieldText(r, store: store, batches: 1) {
                                Text("1 batch = \(y)").font(.footnote).foregroundStyle(Theme.muted)
                            }
                        }
                        Spacer()
                        BatchStepper(value: Binding(get: { plan[rid] ?? .zero },
                                                    set: { writer.planRecipe(r, date: date, batches: $0) }))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: Other tasks

    private var otherTasks: some View {
        let custom = (prep.tomorrowBook?.tasks(in: section) ?? []).filter { $0.recipeId == nil }
        return card(title: "Other tasks", trailing: { EmptyView() }) {
            ForEach(custom) { t in
                Divider().overlay(Theme.line)
                HStack {
                    Text(t.customText ?? t.title ?? "").font(.subheadline)
                    Spacer()
                    Button { writer.removeTask(t) } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(Theme.bad)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove task")
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
            }
            Divider().overlay(Theme.line)
            HStack {
                TextField("e.g. Defrost beef brisket", text: $newTask).onSubmit(addTask)
                Button("Add", action: addTask)
                    .buttonStyle(SmallButtonStyle(background: Theme.appSoft, foreground: Theme.app))
                    .disabled(newTask.collapsingSpaces().isEmpty)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
        }
    }

    // MARK: Made in-house

    @ViewBuilder
    private func madeInHouse(_ book: RecipeBook) -> some View {
        let rows = book.madeInHouse(plan: plan, onHand: onHand)
        if !rows.isEmpty {
            card(title: "Made in-house", trailing: { EmptyView() }) {
                ForEach(rows, id: \.itemId) { m in
                    let item = store.item(m.itemId)
                    let maker = store.recipe(m.recipeId)
                    Divider().overlay(Theme.line)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item?.name ?? m.itemId).font(.subheadline.weight(.semibold))
                            Text("Need \(m.need.formatted()) \(item?.unit ?? "") · Have \(m.have?.formatted() ?? "–") · Made by \(maker?.name ?? "")")
                                .font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
                        }
                        Spacer()
                        if let make = m.makeBatches, let maker {
                            Button("Make \(make.formatted())") { add(maker.id ?? "", batches: (plan[maker.id ?? ""] ?? .zero) + make) }
                                .buttonStyle(SmallButtonStyle(background: Theme.badSoft, foreground: Theme.bad))
                                .accessibilityLabel("Add \(make.formatted()) batch of \(maker.name) to the plan")
                        } else {
                            Text("OK").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ok)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: Helpers

    private func card<Trailing: View, Content: View>(title: String, @ViewBuilder trailing: () -> Trailing,
                                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                trailing()
            }
            .padding(14)
            content()
        }
        .card()
    }

    private func add(_ recipeId: String, batches: Qty) {
        guard let r = store.recipe(recipeId) else { return }
        writer.planRecipe(r, date: date, batches: batches)
    }

    private func addTask() {
        let text = newTask.collapsingSpaces()
        guard !text.isEmpty else { return }
        let orders = (prep.tomorrowBook?.tasks(in: section) ?? []).compactMap(\.sortOrder)
        writer.addCustomTask(text, date: date, section: section, sortOrder: Reorder.nextSortOrder(after: orders))
        newTask = ""
    }
}
