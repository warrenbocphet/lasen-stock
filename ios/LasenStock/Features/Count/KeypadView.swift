import SwiftUI
import LasenCore

/// Custom counting keypad (SPEC §10.2): big display, pack row, ¼ ½ ¾ / Out, number pad, Save · Next.
struct KeypadView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let item: Item
    let kind: CountKind
    let day: DayCounts
    let onSave: (Qty?) -> Void
    let onOut: () -> Void

    @State private var keypad = KeypadState()
    @State private var packIndex = 0
    @State private var taps = 0
    @State private var saved = 0

    private var id: String { item.id ?? "" }
    private var packs: [Pack] { item.packSizes }
    private var pack: Pack? { packs.indices.contains(packIndex) ? packs[packIndex] : nil }
    private var decimalSeparator: String { Locale.current.decimalSeparator ?? "." }

    var body: some View {
        VStack(spacing: 12) {
            header
            display
            if let pack { packRow(pack) }
            fractionRow
            numberPad
            Button(saveTitle) {
                saved += 1
                onSave(keypad.total)
            }
            .buttonStyle(.main)
            .sensoryFeedback(.success, trigger: saved)
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .background(Theme.surface)
        .sensoryFeedback(.selection, trigger: taps)
        .onAppear { keypad.packSize = pack?.size }
    }

    // MARK: Parts

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(item.section.code) · \(store.category(item.categoryId)?.name ?? "")")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.section(item.section))
                Text(item.name)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.ink)
                Text(contextLine)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }
            Spacer()
            Button("Done") { dismiss() }
                .font(.headline)
                .foregroundStyle(Theme.app)
                .frame(minWidth: 44, minHeight: 44)
        }
    }

    private var contextLine: String {
        var parts = ["Par \(item.parQty.formatted())"]
        if kind == .closing, let o = day.openingStock(id) { parts.append("Opening \(o.formatted()) \(item.unit)") }
        if kind == .opening, let p = day.prefill(id) { parts.append("Pre-filled \(p.formatted()) \(item.unit)") }
        parts.append("Now \(day.value(id, kind)?.formatted() ?? "–")")
        return parts.joined(separator: " · ")
    }

    private var display: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(keypad.display())
                    .font(.system(size: 40, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(keypad.hasInput ? Theme.ink : Theme.muted)
                    .contentTransition(.numericText())
                Text(item.unit)
                    .font(.title3)
                    .foregroundStyle(Theme.muted)
            }
            if let line = pack.flatMap({ keypad.sumLine(packName: $0.name, unit: item.unit) }) {
                Text(line)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.section(item.section))
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(Theme.sectionSoft(item.section), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Amount \(keypad.total?.formatted() ?? "none") \(item.unit)")
    }

    private func packRow(_ pack: Pack) -> some View {
        HStack(spacing: 10) {
            keyButton(systemImage: "minus", style: .soft) { keypad.removePack() }
                .frame(width: 50)
                .accessibilityLabel("One \(pack.name) less")
            Group {
                if packs.count > 1 {
                    Menu {
                        ForEach(packs.indices, id: \.self) { i in
                            Button("\(packs[i].name) (\(packs[i].size.formatted()) \(item.unit))") {
                                packIndex = i
                                keypad.packSize = packs[i].size
                            }
                        }
                    } label: { packLabel(pack) }
                } else {
                    packLabel(pack)
                }
            }
            .frame(maxWidth: .infinity)
            keyButton(systemImage: "plus", style: .solid) { keypad.addPack() }
                .frame(width: 50)
                .accessibilityLabel("One \(pack.name) more")
        }
    }

    private func packLabel(_ pack: Pack) -> some View {
        Text("\(keypad.packCount) × \(pack.name) (\(pack.size.formatted()) \(item.unit))")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .monospacedDigit()
    }

    private var fractionRow: some View {
        HStack(spacing: 8) {
            ForEach(1...3, id: \.self) { q in
                keyButton(text: ["¼", "½", "¾"][q - 1], style: .soft) { keypad.fraction(q) }
                    .accessibilityLabel(["Quarter", "Half", "Three quarters"][q - 1])
            }
            keyButton(text: "Out", style: .bad) {
                saved += 1
                onOut()
            }
            .accessibilityLabel("Out. Sets 0 and moves on")
        }
    }

    private var numberPad: some View {
        let rows: [[Key]] = [[.d(1), .d(2), .d(3)], [.d(4), .d(5), .d(6)], [.d(7), .d(8), .d(9)], [.dot, .d(0), .back]]
        return VStack(spacing: 8) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 8) {
                    ForEach(rows[r].indices, id: \.self) { c in
                        let key = rows[r][c]
                        switch key {
                        case .d(let n): keyButton(text: "\(n)", style: .plain) { keypad.digit(n) }
                        case .dot: keyButton(text: decimalSeparator, style: .plain) { keypad.decimal() }
                            .accessibilityLabel("Decimal point")
                        case .back: keyButton(systemImage: "delete.left", style: .plain) { keypad.backspace() }
                            .accessibilityLabel("Delete")
                        }
                    }
                }
            }
        }
    }

    private enum Key { case d(Int), dot, back }
    private enum KeyStyle { case plain, soft, solid, bad }

    private func keyButton(text: String? = nil, systemImage: String? = nil, style: KeyStyle, action: @escaping () -> Void) -> some View {
        Button {
            taps += 1
            action()
        } label: {
            Group {
                if let text { Text(text) } else if let systemImage { Image(systemName: systemImage) }
            }
            .font(.system(size: 22, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(fg(style))
            .background(bg(style), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private func fg(_ s: KeyStyle) -> Color {
        switch s {
        case .plain: Theme.ink
        case .soft: Theme.app
        case .solid: Theme.onApp
        case .bad: .white
        }
    }

    private func bg(_ s: KeyStyle) -> Color {
        switch s {
        case .plain: Theme.fill
        case .soft: Theme.appSoft
        case .solid: Theme.app
        case .bad: Theme.bad
        }
    }

    private var saveTitle: String {
        if !keypad.hasInput {
            if kind == .opening && day.isPrefilled(id) { return "Accept pre-fill · Next" }
            return "Next"
        }
        return "Save · Next"
    }
}

/// Finish review (SPEC §6.6): items not counted yet, each Count as 0 / Skip / Count it.
/// Nothing is set to 0 unless someone chooses it.
struct FinishReviewView: View {
    @Environment(StockWriter.self) private var writer
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    let kind: CountKind
    let section: StockSection
    let date: LocalDate
    let day: DayCounts
    let items: [Item]
    let countItem: (String) -> Void

    @State private var finished = false

    private var remaining: [Item] {
        let handled = day.handled(kind)
        return items.filter { !handled.contains($0.id ?? "") }
    }

    var body: some View {
        NavigationStack {
            Group {
                if finished { doneView } else { reviewList }
            }
            .background(Theme.bg)
            .navigationTitle(finished ? "" : "Finish \(section.code) \(kind.title.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(finished ? "Close" : "Back") { dismiss() } }
            }
        }
    }

    private var reviewList: some View {
        List {
            if remaining.isEmpty {
                Section {
                    Label("Every \(section.code) item has a number.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.ok)
                }
            } else {
                Section {
                    ForEach(remaining) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(item.name).font(.headline)
                            HStack(spacing: 8) {
                                Button("Count as 0") { set(item, .zero, .zeroed) }
                                    .buttonStyle(SmallButtonStyle(background: Theme.badSoft, foreground: Theme.bad))
                                Button("Skip") { set(item, nil, .skipped) }
                                    .buttonStyle(SmallButtonStyle(background: Theme.fill))
                                Spacer()
                                Button("Count it") { if let id = item.id { countItem(id) } }
                                    .buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("\(remaining.count) not counted yet")
                } footer: {
                    Text("Nothing is set to 0 unless you choose it. Skipped items stay without a number.")
                }
                Section {
                    Button("Count all as 0", role: .destructive) { remaining.forEach { set($0, .zero, .zeroed) } }
                    Button("Skip all") { remaining.forEach { set($0, nil, .skipped) } }
                }
            }
            Section {
                Button {
                    writer.finishCount(date: date, section: section, kind: kind)
                    withAnimation { finished = true }
                } label: {
                    Text("Finish \(section.code) \(kind.title.lowercased())")
                }
                .buttonStyle(.main)
                .disabled(!remaining.isEmpty)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var doneView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.ok)
            Text("\(section.code) \(kind.title.lowercased()) done").font(.title2.bold())
            Text(date.short).foregroundStyle(Theme.muted)
            Spacer()
            if kind == .closing {
                Button("Open Order list") { router.tab = .order; dismiss() }.buttonStyle(.main)
                Button("Plan tomorrow's prep") { router.tab = .prep; dismiss() }.buttonStyle(.mainSecondary)
            } else {
                Button("Open Prep") { router.tab = .prep; dismiss() }.buttonStyle(.main)
            }
        }
        .padding(Theme.margin)
        .sensoryFeedback(.success, trigger: finished)
    }

    private func set(_ item: Item, _ value: Qty?, _ state: CountState) {
        writer.setCount(item, date: date, kind: kind, value: value, state: state, existing: item.id.flatMap { day.entry($0, kind) })
    }
}

/// "Add item" while counting (SPEC §10.2): gets a NEW badge until the Owner reviews it.
struct AddItemDuringCountView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let section: StockSection

    @State private var draft = ItemDraft()

    private var problems: [ItemProblem] {
        draft.problems(otherNames: store.otherItemNames(in: section, excluding: nil))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                    Picker("Unit", selection: $draft.unit) {
                        ForEach(Units.common, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Category", selection: $draft.categoryId) {
                        Text("Choose…").tag(String?.none)
                        ForEach(store.categories(in: section)) { Text($0.name).tag($0.id) }
                    }
                } footer: {
                    Text("It gets a NEW badge until the Owner adds par, supplier and price.")
                }
                if !draft.name.isEmpty, let first = problems.first {
                    Section { Label(first.message, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.bad) }
                }
            }
            .navigationTitle("Add \(section.code) item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let order = Reorder.nextSortOrder(after: store.items(inCategory: draft.categoryId).map(\.sortOrder))
                        writer.createItem(draft, section: section, sortOrder: order, isNew: true)
                        dismiss()
                    }
                    .disabled(!problems.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Pick another day to fix (up to 14 days back, never the future).
struct DayPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let today: LocalDate
    let selected: LocalDate
    let onPick: (LocalDate) -> Void

    @State private var date = Date()

    private static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    var body: some View {
        NavigationStack {
            DatePicker("Day", selection: $date, in: Self.asDate(today.adding(days: -14))...Self.asDate(today),
                       displayedComponents: .date)
                .datePickerStyle(.graphical)
                .environment(\.timeZone, TimeZone(identifier: "UTC")!)
                .padding()
                .navigationTitle("Choose a day")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            let c = Self.cal.dateComponents([.year, .month, .day], from: date)
                            onPick(LocalDate(year: c.year!, month: c.month!, day: c.day!))
                            dismiss()
                        }
                    }
                }
                .onAppear { date = Self.asDate(selected) }
        }
        .presentationDetents([.medium, .large])
    }

    static func asDate(_ d: LocalDate) -> Date {
        cal.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: 12))!
    }
}
