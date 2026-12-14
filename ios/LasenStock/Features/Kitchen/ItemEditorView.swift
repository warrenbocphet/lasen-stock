import SwiftUI
import PhotosUI
import LasenCore

enum ItemEditorTarget: Identifiable {
    case new(section: StockSection, categoryId: String?)
    case edit(Item)

    var id: String {
        switch self {
        case .new(let s, let c): "new-\(s.rawValue)-\(c ?? "")"
        case .edit(let item): item.id ?? "item"
        }
    }
}

/// Item detail sheet (SPEC §10.8): photo, name, unit, par, category, supplier, Count stock,
/// Also called, Pack sizes, Delete. Saving a NEW item as Owner clears its badge.
struct ItemEditorView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(SyncMonitor.self) private var sync
    @Environment(\.dismiss) private var dismiss

    let target: ItemEditorTarget

    @State private var draft = ItemDraft()
    @State private var parText = ""
    @State private var packTexts: [String] = []
    @State private var newAlsoCalled = ""
    @State private var photo: PhotoChange = .unchanged
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var confirmDelete = false
    @State private var loaded = false
    @State private var triedSave = false

    enum PhotoChange { case unchanged, new(UIImage), removed }

    private var existing: Item? {
        if case .edit(let item) = target { return store.item(item.id) ?? item }
        return nil
    }

    private var section: StockSection {
        switch target {
        case .new(let s, _): s
        case .edit(let item): item.section
        }
    }

    /// The draft with the typed numbers applied.
    private var finalDraft: ItemDraft {
        var d = draft
        d.par = QtyInput.parse(parText) ?? (parText.trimmingCharacters(in: .whitespaces).isEmpty ? .zero : Qty(-1))
        d.packs = zip(draft.packs, packTexts).map { PackDraft(name: $0.name, size: QtyInput.parse($1)) }
        return d
    }

    private var problems: [ItemProblem] {
        finalDraft.problems(otherNames: store.otherItemNames(in: section, excluding: existing?.id))
    }

    /// Delete button with its confirmation attached (iOS 26 shows the confirmation as a popover pointing at it).
    @ViewBuilder private var deleteSection: some View {
        if existing != nil && session.permissions.canEditItems {
            Section {
                Button("Delete item", role: .destructive) { confirmDelete = true }
                    // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                    .confirmationDialog("Delete \(existing?.name ?? "item")?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete item", role: .destructive) {
                            if let existing { writer.deleteItem(existing) }
                            dismiss()
                        }
                    } message: {
                        Text("It disappears from counts, orders and recipes. Past counts and costs stay.")
                    }
            }
        }
    }

    /// Test hook (LASEN_TEST_CONFIRM_DELETE): show Delete first so the confirmation is on screen for screenshots.
    private var testDeleteFirst: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["LASEN_TEST_CONFIRM_DELETE"] != nil
        #else
        false
        #endif
    }

    var body: some View {
        NavigationStack {
            Form {
                if testDeleteFirst { deleteSection }
                photoSection
                Section {
                    TextField("Name", text: $draft.name)
                        .font(.headline)
                    Picker("Unit", selection: $draft.unit) {
                        ForEach(Units.choices(including: draft.unit), id: \.self) { Text($0).tag($0) }
                    }
                    HStack {
                        Text("Par level")
                        Spacer()
                        TextField("0", text: $parText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 100)
                        Text(draft.unit).foregroundStyle(Theme.muted)
                    }
                    Picker("Category", selection: $draft.categoryId) {
                        Text("Choose…").tag(String?.none)
                        ForEach(store.categories(in: section)) { Text($0.name).tag($0.id) }
                    }
                    Picker("Supplier", selection: $draft.supplierId) {
                        Text("No supplier").tag(String?.none)
                        ForEach(store.sortedSuppliers) { Text($0.name).tag($0.id) }
                    }
                } header: {
                    Text("\(section.code) · \(store.category(draft.categoryId)?.name ?? "No category")")
                }

                Section {
                    Toggle("Count stock", isOn: $draft.countStock).tint(Theme.ok)
                } footer: {
                    Text(draft.countStock
                         ? "Staff count this item at opening and closing."
                         : "Not counted. Staff tap Mark low when it runs out, and it goes on the Order list.")
                }

                alsoCalledSection
                packsSection

                if triedSave || !problems.isEmpty && loaded && !draft.name.isEmpty {
                    if let first = problems.first {
                        Section { Label(first.message, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.bad) }
                    }
                }

                if !testDeleteFirst { deleteSection }
            }
            .navigationTitle(existing == nil ? "New item" : "Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!session.permissions.canEditItems)
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { photo = .new($0) }.ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        photo = .new(image)
                    }
                    pickerItem = nil
                }
            }
            .onAppear(perform: load)
            #if DEBUG
            .task {
                // Test hook: LASEN_TEST_CONFIRM_DELETE=1 shows the delete confirmation.
                guard ProcessInfo.processInfo.environment["LASEN_TEST_CONFIRM_DELETE"] != nil else { return }
                try? await Task.sleep(for: .seconds(1))
                confirmDelete = true
            }
            #endif
        }
    }

    // MARK: Sections

    private var photoSection: some View {
        Section {
            HStack(spacing: 14) {
                Group {
                    switch photo {
                    case .new(let image):
                        Image(uiImage: image).resizable().scaledToFill()
                    case .removed:
                        ItemThumb(name: draft.name.isEmpty ? "?" : draft.name, section: section, size: 72)
                    case .unchanged:
                        ItemPhotoView(path: existing?.photoPath, name: draft.name.isEmpty ? "?" : draft.name,
                                      section: section, size: 72, corner: 14)
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    if CameraPicker.isAvailable {
                        Button { showCamera = true } label: { Label("Take photo", systemImage: "camera") }
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Choose photo", systemImage: "photo")
                    }
                    if hasPhoto {
                        Button(role: .destructive) { photo = .removed } label: { Label("Remove photo", systemImage: "trash") }
                    }
                }
                .buttonStyle(.borderless)
                .font(.subheadline)
            }
        } footer: {
            Text("Optional. A photo helps staff find the item.")
        }
    }

    private var hasPhoto: Bool {
        switch photo {
        case .new: true
        case .removed: false
        case .unchanged: existing?.photoPath != nil
        }
    }

    private var alsoCalledSection: some View {
        Section {
            ForEach(draft.alsoCalled, id: \.self) { name in
                HStack {
                    Text(name)
                    Spacer()
                    Button {
                        draft.alsoCalled.removeAll { $0 == name }
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove \(name)")
                }
            }
            HStack {
                TextField("Add a name, e.g. ớt", text: $newAlsoCalled)
                    .textInputAutocapitalization(.never)
                    .onSubmit(addAlsoCalled)
                Button("Add", action: addAlsoCalled)
                    .buttonStyle(.borderless)
                    .disabled(newAlsoCalled.collapsingSpaces().isEmpty)
            }
        } header: {
            Text("Also called")
        } footer: {
            Text("Used by search and invoice matching. Screens stay in English.")
        }
    }

    private var packsSection: some View {
        Section {
            ForEach(draft.packs.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    Text("1")
                    TextField("box", text: $draft.packs[i].name)
                        .textInputAutocapitalization(.never)
                        .frame(maxWidth: 110)
                    Text("=")
                    TextField("5", text: $packTexts[i])
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 70)
                    Text(draft.unit).foregroundStyle(Theme.muted)
                    Spacer()
                    Button {
                        draft.packs.remove(at: i)
                        packTexts.remove(at: i)
                    } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(Theme.bad)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove pack size")
                }
            }
            Button {
                draft.packs.append(PackDraft(name: "", size: nil))
                packTexts.append("")
            } label: {
                Label("Add pack size", systemImage: "plus")
            }
        } header: {
            Text("Pack sizes")
        } footer: {
            Text("Staff can count in packs (2 cartons + 3 kg), and invoices convert packs to \(draft.unit).")
        }
    }

    // MARK: Actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        switch target {
        case .new(_, let categoryId):
            draft = ItemDraft(categoryId: categoryId)
            parText = ""
        case .edit(let item):
            draft = item.draft
            parText = item.par == nil ? "" : QtyInput.text(item.parQty)
            packTexts = draft.packs.map { QtyInput.text($0.size) }
        }
    }

    private func addAlsoCalled() {
        let n = newAlsoCalled.collapsingSpaces()
        guard !n.isEmpty, !draft.alsoCalled.contains(where: { $0.caseInsensitiveCompare(n) == .orderedSame }) else {
            newAlsoCalled = ""
            return
        }
        draft.alsoCalled.append(n)
        newAlsoCalled = ""
    }

    private func save() {
        triedSave = true
        guard problems.isEmpty, let restaurantId = session.restaurantId else { return }
        let d = finalDraft.cleaned()
        let itemId: String
        if let existing {
            // Moving to another category puts it at the end there.
            let moved = d.categoryId != existing.categoryId
            let order = moved ? Reorder.nextSortOrder(after: store.items(inCategory: d.categoryId).map(\.sortOrder)) : nil
            writer.updateItem(existing, d, newSortOrder: order, clearNew: session.permissions.role == .owner)
            itemId = existing.id ?? ""
        } else {
            let order = Reorder.nextSortOrder(after: store.items(inCategory: d.categoryId).map(\.sortOrder))
            itemId = writer.createItem(d, section: section, sortOrder: order)
        }
        switch photo {
        case .unchanged: break
        case .removed: writer.setPhoto(itemId: itemId, path: nil)
        case .new(let image):
            if let data = Photos.jpeg(image, maxLongEdge: 800) {
                let path = Photos.itemPhotoPath(restaurantId: restaurantId, itemId: itemId)
                let writer = writer
                Photos.upload(data, to: path, sync: sync) { writer.setPhoto(itemId: itemId, path: path) }
            }
        }
        dismiss()
    }
}
