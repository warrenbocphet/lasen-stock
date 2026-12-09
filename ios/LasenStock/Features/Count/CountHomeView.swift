import SwiftUI
import LasenCore

/// Count tab: Opening and Closing (SPEC §10.2, §10.3). The most-used screen, built for speed.
struct CountHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Environment(PrepModel.self) private var prep
    @Environment(OrderModel.self) private var orders
    @Environment(InvoicesModel.self) private var invoices

    @SceneStorage("count.kind") private var kind: CountKind = .closing
    @State private var pickedDate: LocalDate?
    @State private var now = Date()
    @State private var book: CountBook?
    @State private var query = ""
    @State private var keypadItemId: String?
    @State private var showReview = false
    @State private var showAddItem = false
    @State private var showDayPicker = false
    @State private var editing: ItemEditorTarget?
    @State private var lowOpen = true
    @State private var showInvoices = false

    private var calendar: TradingDayCalendar { session.restaurant?.tradingCalendar ?? TradingDayCalendar() }
    private var today: LocalDate { calendar.tradingDate(at: now) }
    private var date: LocalDate { pickedDate ?? today }
    private var section: StockSection { router.section }
    private var day: DayCounts { book?.day ?? DayCounts(date: date, entries: [], deliveries: []) }

    /// Counted items in this section, in list order.
    private var countedItems: [Item] {
        store.categories(in: section).flatMap { store.items(in: $0) }.filter(\.isCounted)
    }

    private var notCountedItems: [Item] {
        store.categories(in: section).flatMap { store.items(in: $0, matching: query) }.filter { !$0.isCounted }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    headerSection
                    if !store.isLoaded || book?.isLoaded != true {
                        Section { SkeletonRows() }
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    } else if countedItems.isEmpty && notCountedItems.isEmpty && query.isEmpty {
                        Section {
                            EmptyStateView(systemImage: "shippingbox", title: "No items yet",
                                           message: "Add items in Kitchen › Items.",
                                           buttonTitle: "Open Kitchen") { router.tab = .kitchen }
                        }
                        .listRowBackground(Color.clear)
                    } else {
                        categorySections
                        addItemSection
                        notCountedSection
                    }
                    Color.clear.frame(height: 70).listRowBackground(Color.clear)
                }
                .listStyle(.insetGrouped)
                .listSectionSpacing(14)
                .scrollContentBackground(.hidden)
                .background(Theme.bg)
                .scrollDismissesKeyboard(.immediately)
                .onChange(of: keypadItemId) { _, id in
                    if let id { withAnimation { proxy.scrollTo(id, anchor: .center) } }
                }
            }
            .safeAreaInset(edge: .bottom) { finishButton }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: Binding(get: { keypadItemId != nil }, set: { if !$0 { keypadItemId = nil } })) {
            if let id = keypadItemId, let item = store.item(id) {
                KeypadView(item: item, kind: kind, day: day,
                           onSave: { value in save(item, value: value) },
                           onOut: { save(item, value: .zero) })
                    .id(id)
                    .presentationDetents([.large])
            }
        }
        .sheet(isPresented: $showReview) {
            FinishReviewView(kind: kind, section: section, date: date, day: day, items: countedItems,
                             countItem: { id in
                                 showReview = false
                                 Task { try? await Task.sleep(for: .milliseconds(400)); keypadItemId = id }
                             })
        }
        .sheet(isPresented: $showAddItem) {
            AddItemDuringCountView(section: section)
        }
        .sheet(isPresented: $showDayPicker) {
            DayPickerView(today: today, selected: date) { picked in
                pickedDate = picked == today ? nil : picked
            }
        }
        .sheet(item: $editing) { ItemEditorView(target: $0) }
        .sheet(isPresented: $showInvoices) { InvoicesView(deliveryDate: date) }
        .task(id: date) { loadBook() }
        #if DEBUG
        .onAppear {
            let env = ProcessInfo.processInfo.environment
            if let k = env["LASEN_TEST_COUNT_KIND"].flatMap(CountKind.init(rawValue:)) { kind = k }
            if env["LASEN_TEST_INVOICES"] != nil { showInvoices = true }
            if let id = env["LASEN_TEST_KEYPAD"] {
                Task { try? await Task.sleep(for: .seconds(2)); keypadItemId = id }
            }
        }
        #endif
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = Date() }
        }
    }

    // MARK: Header

    private var headerSection: some View {
        @Bindable var router = router
        return Section {
            VStack(alignment: .leading, spacing: 12) {
                MainScreenHeader(title: kind.title) {
                    Button { showDayPicker = true } label: {
                        HStack(spacing: 4) {
                            Text(date == today ? "Today · \(date.short)" : date.short)
                            Image(systemName: "chevron.down").font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.app)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Day: \(date.short). Change day")
                }
                if session.permissions.canSeeOwnerDayStatus { dayStatus }
                if date != today { notTodayBanner }
                if kind == .opening {
                    InvoicesCard(date: date) { showInvoices = true }
                }
                if kind == .opening && date == today && prep.waiting(in: section) > 0 {
                    Button { router.tab = .prep } label: {
                        HStack {
                            Image(systemName: "list.bullet.clipboard")
                            Text("\(prep.waiting(in: section)) prep tasks waiting")
                            Spacer()
                            Text("Open Prep ›").fontWeight(.semibold)
                        }
                        .font(.subheadline)
                        .foregroundStyle(Theme.app)
                        .padding(12)
                        .background(Theme.appSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Picker("Count", selection: $kind) {
                    ForEach(CountKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                SectionSwitch(selection: $router.section)
                SearchField(text: $query)
                if store.isLoaded && !countedItems.isEmpty {
                    ProgressHeader(section: section, label: "Counted", done: handledCount, total: countedItems.count,
                                   note: othersNote ?? (kind == .opening && !prefilledItems.isEmpty ? "\(prefilledItems.count) pre-filled" : nil))
                    if kind == .opening { prefillStrip }
                }
            }
            .padding(.horizontal, 4)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    /// "Today: Opening ✓ · Closing ✗ · Invoices 2 · Prep 5/7 · Issues 1" (Owner only). Each part opens its screen.
    private var dayStatus: some View {
        let sections = Set(store.items.filter(\.isCounted).map(\.section))
        let finished = orders.todayBook?.finished ?? [:]
        let tasks = prep.todayBook?.tasks ?? []
        let parts = DayStatus.parts(
            openingDone: DayStatus.done(finished: finished[.opening] ?? [], sectionsWithItems: sections),
            closingDone: DayStatus.done(finished: finished[.closing] ?? [], sectionsWithItems: sections),
            invoices: invoices.on(today).count,
            prepDone: tasks.filter { $0.state != .todo }.count, prepTotal: tasks.count,
            issues: store.openIssues.count)
        return HStack(spacing: 6) {
            Text("Today:").fontWeight(.semibold).foregroundStyle(Theme.ink)
            ForEach(parts, id: \.text) { part in
                Button {
                    switch part.target {
                    case .opening: pickedDate = nil; kind = .opening
                    case .closing: pickedDate = nil; kind = .closing
                    case .invoices: showInvoices = true
                    case .prep, .issues: router.tab = .prep
                    }
                } label: {
                    Text(part.text)
                        .foregroundStyle(part.good == true ? Theme.ok : (part.good == false ? Theme.bad : Theme.muted))
                }
                .buttonStyle(.plain)
            }
        }
        .font(.footnote)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var notTodayBanner: some View {
        HStack(spacing: 8) {
            Text("\(Text("Not today.").bold()) You are fixing \(date.short).")
                .font(.subheadline)
            Spacer()
            Button("Back to today") { pickedDate = nil }
                .buttonStyle(SmallButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.badSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var handledCount: Int {
        let handled = day.handled(kind)
        return countedItems.filter { handled.contains($0.id ?? "") }.count
    }

    private var prefilledItems: [(Item, Qty)] {
        countedItems.compactMap { item in
            guard let id = item.id, day.isPrefilled(id), let p = day.prefill(id) else { return nil }
            return (item, p)
        }
    }

    private var othersNote: String? {
        let ids = Set(countedItems.compactMap(\.id))
        let names = CountFlow.othersCounting(entries: day.entries(kind).filter { ids.contains($0.itemId) },
                                             me: session.uid ?? "", now: now)
            .map { store.member($0)?.name ?? "Someone" }
        return CountFlow.othersLabel(names)
    }

    @ViewBuilder
    private var prefillStrip: some View {
        let pending = prefilledItems
        if !pending.isEmpty {
            HStack(spacing: 10) {
                Text("Pre-filled = last closing + today's delivery. Change only what's different.")
                    .font(.footnote)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Accept all") { writer.acceptPrefills(pending, date: date) }
                    .buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
                    .accessibilityHint("Confirms \(pending.count) pre-filled values")
            }
            .padding(10)
            .background(Theme.sectionSoft(section), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: Lists

    @ViewBuilder
    private var categorySections: some View {
        let groups = store.categories(in: section)
            .map { ($0, store.items(in: $0, matching: query).filter(\.isCounted)) }
            .filter { !$0.1.isEmpty }
        if groups.isEmpty && !query.isEmpty && notCountedItems.isEmpty {
            Section {
                EmptyStateView(systemImage: "magnifyingglass", title: "Nothing found",
                               message: "No \(section.code) item matches “\(query)”.")
            }
            .listRowBackground(Color.clear)
        }
        ForEach(groups, id: \.0.id) { category, items in
            Section {
                ForEach(items) { item in
                    CountRow(item: item, kind: kind, day: day, me: session.uid ?? "",
                             onChange: { save(item, value: $0, advance: false) },
                             onOpenKeypad: { keypadItemId = item.id },
                             onConfirmCheck: { writer.confirmCheck(item, date: date, kind: kind) })
                        .id(item.id)
                        .listRowInsets(EdgeInsets())
                        .swipeActions(edge: .trailing) {
                            if let id = item.id, let entry = day.entry(id, kind) {
                                Button("Clear") { writer.clearCount(item, date: date, kind: kind, existing: entry) }
                                    .tint(Theme.bad)
                            }
                        }
                        .contextMenu {
                            if let id = item.id, let entry = day.entry(id, kind) {
                                Button(role: .destructive) {
                                    writer.clearCount(item, date: date, kind: kind, existing: entry)
                                } label: { Label("Clear value", systemImage: "xmark.circle") }
                            }
                            Button { editing = .edit(item) } label: { Label("Open item", systemImage: "pencil") }
                        }
                }
            } header: {
                CategoryHeader(name: category.name, section: section)
                    .textCase(nil)
            }
        }
    }

    @ViewBuilder
    private var addItemSection: some View {
        if session.permissions.canEditItems && query.isEmpty {
            Section {
                Button { showAddItem = true } label: {
                    Label("Add item", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.app)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                }
                .buttonStyle(.plain)
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    @ViewBuilder
    private var notCountedSection: some View {
        let items = notCountedItems
        if !items.isEmpty {
            Section(isExpanded: $lowOpen) {
                ForEach(items) { item in
                    NotCountedRow(item: item) { writer.setLow(item, !item.isLow) }
                        .listRowInsets(EdgeInsets())
                }
            } header: {
                Text("Not counted items · \(items.count)")
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    @ViewBuilder
    private var finishButton: some View {
        if store.isLoaded && !countedItems.isEmpty {
            Button("Finish \(section.code) \(kind.title.lowercased())") { showReview = true }
                .buttonStyle(.main)
                .padding(.horizontal, Theme.margin)
                .padding(.bottom, 6)
        }
    }

    // MARK: Actions

    private func loadBook() {
        guard book?.date != date else { return }
        book?.stop()
        let b = CountBook(restaurant: store.ref, date: date)
        b.start()
        book = b
    }

    /// Saves a value. From the keypad (`advance`), moves to the next uncounted item, or the review.
    private func save(_ item: Item, value: Qty?, advance: Bool = true) {
        guard let id = item.id else { return }
        let wasPrefilled = kind == .opening && day.isPrefilled(id)
        if let value {
            writer.setCount(item, date: date, kind: kind, value: value, existing: day.entry(id, kind))
        } else if wasPrefilled, let p = day.prefill(id) {
            // Save with nothing typed on a pre-filled row confirms the pre-fill.
            writer.setCount(item, date: date, kind: kind, value: p, existing: day.entry(id, kind))
        }
        guard advance else { return }
        var done = day.handled(kind)
        if value != nil || wasPrefilled { done.insert(id) }
        if let next = CountFlow.nextUncounted(after: id, order: countedItems.compactMap(\.id), counted: done) {
            keypadItemId = next
        } else {
            keypadItemId = nil
            Task { try? await Task.sleep(for: .milliseconds(400)); showReview = true }
        }
    }
}

/// One counted item: thumbnail, name, par line, stepper, who/when, check warning.
struct CountRow: View {
    @Environment(RestaurantStore.self) private var store
    let item: Item
    let kind: CountKind
    let day: DayCounts
    let me: String
    let onChange: (Qty) -> Void
    let onOpenKeypad: () -> Void
    let onConfirmCheck: () -> Void

    private var id: String { item.id ?? "" }
    private var entry: CountEntry? { day.entry(id, kind) }
    private var prefilled: Bool { kind == .opening && day.isPrefilled(id) }
    private var shown: Qty? { day.value(id, kind) ?? (prefilled ? day.prefill(id) : nil) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                ItemPhotoView(path: item.photoPath, name: item.name, section: item.section)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Text(meta)
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                QuantityStepper(value: shown, expected: day.expected(id, kind), unit: item.unit,
                                prefilled: prefilled, onChange: onChange, onTapValue: onOpenKeypad)
            }
            whoLine
                .padding(.leading, 50)
            if let check = day.check(id, kind) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.bad)
                    Text(check.message(unit: item.unit))
                        .font(.footnote)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("It's right", action: onConfirmCheck)
                        .buttonStyle(SmallButtonStyle())
                }
                .padding(.leading, 10)
                .padding(6)
                .background(Theme.badSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.leading, 50)
                .sensoryFeedback(.warning, trigger: check)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
    }

    private var meta: String {
        var parts = ["Par \(item.parQty.formatted()) \(item.unit)"]
        if kind == .closing, let o = day.openingStock(id) { parts.append("Opening \(o.formatted())") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var whoLine: some View {
        if let change = entry?.lastChange, entry?.isCounted == true {
            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                Text("\(name(change.by)) changed \(change.from?.formatted() ?? "–") → \(change.to?.formatted() ?? "–") · \(WhoWhen.when(change.at, now: ctx.date))")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        } else if let e = entry, e.isCounted, let by = e.countedBy, let at = e.countedAt {
            WhoWhenLabel(name: e.state == .zeroed ? "\(name(by)) · counted as 0" : name(by), date: at)
        } else if prefilled, let source = day.prefillSource(id) {
            Text(source)
                .font(.caption)
                .foregroundStyle(Theme.section(item.section))
                .lineLimit(2)
        }
    }

    private func name(_ uid: String) -> String {
        uid == me ? "You" : (store.member(uid)?.name ?? "Someone")
    }
}

/// Not-counted item with a Mark low pill (SPEC §10.2).
struct NotCountedRow: View {
    let item: Item
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ItemPhotoView(path: item.photoPath, name: item.name, section: item.section, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(item.isLow ? "Marked low · on Order list" : "Not counted · \(item.unit)")
                    .font(.footnote)
                    .foregroundStyle(item.isLow ? Theme.bad : Theme.muted)
            }
            Spacer()
            Button(action: toggle) {
                Text(item.isLow ? "Low ✓" : "Mark low")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .foregroundStyle(item.isLow ? .white : Theme.app)
                    .background(item.isLow ? Theme.bad : Theme.appSoft, in: Capsule())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: item.isLow)
            .accessibilityLabel(item.isLow ? "Marked low. Tap to clear" : "Mark low")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
