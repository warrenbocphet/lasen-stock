import SwiftUI
import LasenCore

/// Suppliers list (SPEC §10.8): name and "SMS · cut-off 4:00 pm daily".
struct SuppliersView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @State private var adding = false

    var body: some View {
        List {
            if store.suppliers.isEmpty {
                EmptyStateView(systemImage: "shippingbox", title: "No suppliers yet",
                               message: "Add the suppliers you order from. Each item can then have one.")
                    .listRowBackground(Color.clear)
            }
            ForEach(store.sortedSuppliers) { s in
                NavigationLink {
                    SupplierEditorView(supplier: s)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.name).font(.headline)
                        Text(s.summary).font(.footnote).foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, 2)
                }
            }
            if session.permissions.canEditItems {
                Button {
                    adding = true
                } label: {
                    Label("Add supplier", systemImage: "plus")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Suppliers")
        .sheet(isPresented: $adding) {
            NavigationStack { SupplierEditorView(supplier: nil) }
        }
    }
}

/// Supplier detail: name, contact, how they take orders, order cut-off and days (SPEC §10.8).
struct SupplierEditorView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss

    let supplier: Supplier?
    @State private var draft = SupplierDraft()
    @State private var loaded = false
    @State private var confirmDelete = false

    private var problems: [SupplierProblem] {
        draft.problems(otherNames: store.suppliers.filter { $0.id != supplier?.id }.map(\.name))
    }

    var body: some View {
        let items = store.items(supplier: supplier?.id ?? "-")
        Form {
            Section {
                TextField("Name", text: $draft.name).font(.headline)
                TextField(draft.channel.contactPrompt, text: $draft.contact)
                    .keyboardType(draft.channel == .email ? .emailAddress : .phonePad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Picker("Takes orders by", selection: $draft.channel) {
                    ForEach(OrderChannel.allCases) { Text($0.label).tag($0) }
                }
            }
            Section {
                DatePicker("Order cut-off", selection: cutoffBinding, displayedComponents: .hourAndMinute)
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { i in
                        let day = i + 1
                        let on = draft.days.contains(day)
                        Button {
                            if on { draft.days.removeAll { $0 == day } } else { draft.days.append(day) }
                        } label: {
                            Text(CutoffDays.letters[i])
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .foregroundStyle(on ? Theme.onApp : Theme.muted)
                                .background(on ? Theme.app : Theme.fill, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][i])
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            } header: {
                Text("Order days")
            } footer: {
                Text("A reminder goes out 30 min before cut-off when there are items to order. \(items.count) \(items.count == 1 ? "item uses" : "items use") this supplier.")
            }
            if !items.isEmpty {
                Section("Items") {
                    ForEach(items) { item in
                        HStack {
                            Text(item.name)
                            Spacer()
                            Text(item.section.code).font(.caption.weight(.bold)).foregroundStyle(Theme.section(item.section))
                        }
                    }
                }
            }
            if let first = problems.first, loaded, !draft.name.isEmpty || supplier != nil {
                Section { Label(first.message, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.bad) }
            }
            if supplier != nil, session.permissions.canEditItems {
                Section {
                    Button("Delete supplier", role: .destructive) { confirmDelete = true }
                        // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                        .confirmationDialog("Delete \(supplier?.name ?? "supplier")?", isPresented: $confirmDelete, titleVisibility: .visible) {
                            Button("Delete supplier", role: .destructive) {
                                if let supplier { writer.deleteSupplier(supplier, items: items) }
                                dismiss()
                            }
                        } message: {
                            Text(items.isEmpty ? "No items use this supplier." : "\(items.count) items will have no supplier.")
                        }
                }
            }
        }
        .navigationTitle(supplier == nil ? "New supplier" : "Supplier")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if supplier == nil {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(!problems.isEmpty || !session.permissions.canEditItems)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let supplier { draft = supplier.draft }
        }
    }

    private var cutoffBinding: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: draft.cutoff.minutes / 60, minute: draft.cutoff.minutes % 60, second: 0, of: .now) ?? .now },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                draft.cutoff = TimeOfDay(hour: c.hour ?? 16, minute: c.minute ?? 0)
            }
        )
    }

    private func save() {
        guard problems.isEmpty else { return }
        if let supplier {
            writer.updateSupplier(supplier, draft)
        } else {
            writer.createSupplier(draft, sortOrder: Reorder.nextSortOrder(after: store.suppliers.map(\.sortOrder)))
        }
        dismiss()
    }
}
