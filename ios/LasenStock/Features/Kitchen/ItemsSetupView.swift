import SwiftUI
import LasenCore

/// Kitchen › Items: the setup screen (SPEC §10.8, design Items.dc.html).
/// Collapsible categories, Count stock switches, add / rename / delete, and the Suppliers entry.
struct ItemsSetupView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    let section: StockSection
    let query: String

    @State private var expanded: Set<String> = []
    @State private var editing: ItemEditorTarget?
    @State private var categoryDialog: CategoryDialog?
    @State private var categoryName = ""
    @State private var deleting: Category?

    private var canEdit: Bool { session.permissions.canEditItems }
    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                SuppliersView()
            } label: {
                HStack {
                    Image(systemName: "shippingbox").foregroundStyle(Theme.app)
                    Text("Suppliers").font(.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(store.suppliers.count)").foregroundStyle(Theme.muted).monospacedDigit()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .card()
            }
            .buttonStyle(.plain)

            if !store.isLoaded {
                SkeletonRows()
            } else {
                let categories = store.categories(in: section)
                if categories.isEmpty {
                    EmptyStateView(systemImage: "square.stack", title: "No categories yet",
                                   message: "Add a category, then add items into it.")
                }
                ForEach(categories) { category in
                    categoryCard(category)
                }
                if canEdit {
                    Button {
                        categoryName = ""
                        categoryDialog = .add
                    } label: {
                        Label("Add category", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(Theme.app)
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $editing) { target in
            ItemEditorView(target: target)
        }
        #if DEBUG
        .task {
            // Test hook for simulator screenshots: LASEN_TEST_EDIT_ITEM=<item id> opens that item.
            guard let id = ProcessInfo.processInfo.environment["LASEN_TEST_EDIT_ITEM"] else { return }
            for _ in 0..<40 where store.item(id) == nil { try? await Task.sleep(for: .milliseconds(250)) }
            if let item = store.item(id) { editing = .edit(item) }
        }
        #endif
        .sheet(item: $deleting) { category in
            DeleteCategorySheet(category: category)
        }
        .alert(categoryDialog?.title ?? "", isPresented: Binding(get: { categoryDialog != nil }, set: { if !$0 { categoryDialog = nil } })) {
            TextField("Category name", text: $categoryName)
            Button("Cancel", role: .cancel) {}
            Button("Save") { saveCategory() }
        } message: {
            Text(section == .boh ? "BOH · Kitchen · Storeroom" : "FOH · Floor · Bar")
        }
    }

    // MARK: Category card

    private func categoryCard(_ category: Category) -> some View {
        let all = store.items(in: category)
        let shown = searching ? store.items(in: category, matching: query) : all
        let isOpen = searching || expanded.contains(category.id ?? "")
        let newCount = all.filter(\.needsOwnerReview).count

        return Group {
            if !searching || !shown.isEmpty {
                VStack(spacing: 0) {
                    Button {
                        guard let id = category.id, !searching else { return }
                        withAnimation(.snappy) {
                            if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text("\(category.name) · \(all.count)")
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                                .monospacedDigit()
                            if newCount > 0 {
                                Text("\(newCount) NEW")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .foregroundStyle(Theme.app)
                                    .background(Theme.appSoft, in: Capsule())
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                                .rotationEffect(.degrees(isOpen ? 90 : 0))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(isOpen ? "Collapse" : "Expand")
                    .contextMenu { if canEdit { categoryMenu(category) } }

                    if isOpen {
                        ForEach(shown) { item in
                            Divider().overlay(Theme.line)
                            SetupItemRow(item: item, canEdit: canEdit) {
                                editing = .edit(item)
                            }
                        }
                        if canEdit && !searching {
                            Divider().overlay(Theme.line)
                            Button {
                                editing = .new(section: section, categoryId: category.id)
                            } label: {
                                Label("Add item to \(category.name)", systemImage: "plus")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.app)
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .card()
            }
        }
    }

    @ViewBuilder
    private func categoryMenu(_ category: Category) -> some View {
        Button {
            categoryName = category.name
            categoryDialog = .rename(category)
        } label: { Label("Rename", systemImage: "pencil") }
        Button(role: .destructive) {
            deleting = category
        } label: { Label("Delete category", systemImage: "trash") }
    }

    private func saveCategory() {
        let name = categoryName.collapsingSpaces()
        guard !name.isEmpty, let dialog = categoryDialog else { return }
        switch dialog {
        case .add:
            let orders = store.categories(in: section).map(\.sortOrder)
            writer.addCategory(name: name, section: section, sortOrder: Reorder.nextSortOrder(after: orders))
        case .rename(let c):
            writer.renameCategory(c, to: name)
        }
        categoryDialog = nil
    }
}

enum CategoryDialog: Equatable {
    case add
    case rename(Category)

    var title: String {
        switch self {
        case .add: "New category"
        case .rename: "Rename category"
        }
    }
}

/// One item on the setup screen: name, "kg · Par 1 · Fresh Veg Co", Count stock switch.
struct SetupItemRow: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    let item: Item
    let canEdit: Bool
    let open: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: open) {
                HStack(spacing: 10) {
                    ItemPhotoView(path: item.photoPath, name: item.name, section: item.section, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(item.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                            if item.needsOwnerReview { StatusBadge(kind: .new) }
                        }
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(item.needsOwnerReview ? Theme.app : Theme.muted)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit item")

            VStack(spacing: 0) {
                Toggle("Count stock", isOn: Binding(
                    get: { item.isCounted },
                    set: { writer.setCountStock(item, $0) }
                ))
                .labelsHidden()
                .tint(Theme.ok)
                .disabled(!canEdit)
                Text("Count").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Count stock")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var subtitle: String {
        if item.needsOwnerReview { return "\(item.unit) · added during a count · needs par and supplier" }
        var parts = [item.unit, item.isCounted ? "Par \(item.parQty.formatted())" : "not counted"]
        if let s = store.supplier(item.supplierId) { parts.append(s.name) }
        return parts.joined(separator: " · ")
    }
}

/// Deleting a category with items asks where to move them (SPEC §10.8).
struct DeleteCategorySheet: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let category: Category
    @State private var targetId: String?

    var body: some View {
        let items = store.items(inCategory: category.id)
        let others = store.categories(in: category.section).filter { $0.id != category.id }
        NavigationStack {
            Form {
                if items.isEmpty {
                    Section {
                        Text("“\(category.name)” has no items. Delete it?")
                    }
                } else {
                    Section {
                        Text("“\(category.name)” holds \(items.count) \(items.count == 1 ? "item" : "items"). Move them to another category first.")
                    }
                    if others.isEmpty {
                        Section {
                            Text("There is no other \(category.section.code) category. Add one first, then delete this one.")
                                .foregroundStyle(Theme.bad)
                        }
                    } else {
                        Section("Move items to") {
                            Picker("Category", selection: $targetId) {
                                Text("Choose…").tag(String?.none)
                                ForEach(others) { Text($0.name).tag($0.id) }
                            }
                            .pickerStyle(.inline)
                            .labelsHidden()
                        }
                    }
                }
                Section {
                    Button(items.isEmpty ? "Delete category" : "Move items and delete", role: .destructive) {
                        let target = others.first { $0.id == targetId }
                        writer.deleteCategory(category, moving: items, to: target,
                                              targetOrders: store.items(inCategory: target?.id).map(\.sortOrder))
                        dismiss()
                    }
                    .disabled(!items.isEmpty && targetId == nil)
                }
            }
            .navigationTitle("Delete \(category.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Reorder categories and items by dragging. This order drives every list in the app.
struct ReorderView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let section: StockSection

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.categories(in: section)) { c in
                        Text(c.name).font(.headline)
                    }
                    .onMove { from, to in
                        writer.reorderCategories(Reorder.moving(store.categories(in: section), fromOffsets: from, toOffset: to))
                    }
                } header: {
                    Text("Categories")
                } footer: {
                    Text("Drag to change the order. Counting, Order and Prep follow this order.")
                }
                ForEach(store.categories(in: section)) { c in
                    Section(c.name) {
                        ForEach(store.items(in: c)) { item in
                            Text(item.name)
                        }
                        .onMove { from, to in
                            writer.reorderItems(Reorder.moving(store.items(in: c), fromOffsets: from, toOffset: to))
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reorder \(section.code)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
