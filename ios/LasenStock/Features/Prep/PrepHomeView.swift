import SwiftUI
import PhotosUI
import LasenCore

/// Prep tab (SPEC §10.5): Today's prep / Plan for tomorrow.
struct PrepHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(PrepModel.self) private var prep
    @SceneStorage("prep.mode") private var mode: Mode = .today
    @State private var showIssues = false

    enum Mode: String, CaseIterable, Identifiable {
        case today, plan
        var id: String { rawValue }
        var title: String { self == .today ? "Today's prep" : "Plan for tomorrow" }
    }

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: "Prep") {
                        if session.permissions.canResolvePrepIssues && !store.openIssues.isEmpty {
                            Button { showIssues = true } label: {
                                Label("Issues · \(store.openIssues.count)", systemImage: "exclamationmark.bubble")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.bad)
                            }
                            .frame(minHeight: 44)
                        }
                    }
                    Picker("Prep", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    SectionSwitch(selection: $router.section)
                    switch mode {
                    case .today: TodayPrepView(section: router.section) { mode = .plan }
                    case .plan: PlanTomorrowView(section: router.section)
                    }
                }
                .screenPadding()
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showIssues) { IssuesView() }
            #if DEBUG
            .onAppear {
                if let m = ProcessInfo.processInfo.environment["LASEN_TEST_PREP"].flatMap(Mode.init(rawValue:)) { mode = m }
            }
            #endif
        }
    }
}

// MARK: - Today's prep

struct TodayPrepView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(PrepModel.self) private var prep
    @Environment(OrderModel.self) private var orders
    let section: StockSection
    let openPlan: () -> Void

    @State private var cooking: PrepTaskDoc?
    @State private var skipping: PrepTaskDoc?
    @State private var raising: PrepTaskDoc?

    var body: some View {
        let tasks = PrepOrdering.sorted(prep.todayBook?.tasks(in: section) ?? [], book: store.recipeBook)
        let progress = PrepOrdering.progress(tasks)
        VStack(alignment: .leading, spacing: 12) {
            if prep.todayBook?.isLoaded != true {
                SkeletonRows(count: 3)
            } else if tasks.isEmpty {
                EmptyStateView(systemImage: "list.bullet.clipboard", title: "Nothing planned for today",
                               message: "Closing staff plan the next day's prep in Plan for tomorrow.",
                               buttonTitle: "Plan for tomorrow", action: openPlan)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Today · \(prep.today.short)").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                    ProgressHeader(section: section, label: "Done", done: progress.done, total: progress.total)
                    if let first = tasks.first, let by = first.plannedBy {
                        Text("Planned by \(store.member(by)?.name ?? "someone") at closing · \(prep.today.adding(days: -1).short)")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                        PrepTaskRow(task: task,
                                    tick: { writer.setTaskDone(task, task.state == .todo) },
                                    open: { cooking = task },
                                    skip: { skipping = task },
                                    raise: { raising = task })
                            .overlay(alignment: .top) { if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) } }
                    }
                }
                .card()
                .animation(.snappy, value: tasks.map(\.state))
                IngredientCheckView(plan: prep.todayBook?.plan(in: section) ?? [:], day: orders.todayBook?.day)
            }
        }
        .fullScreenCover(item: $cooking) { CookView(task: $0) }
        .sheet(item: $skipping) { SkipTaskView(task: $0) }
        .sheet(item: $raising) { RaiseIssueView(task: $0) }
    }
}

/// Task row: 44 pt tick circle, title, "1 batch = …", skip / raise issue actions.
struct PrepTaskRow: View {
    @Environment(RestaurantStore.self) private var store
    let task: PrepTaskDoc
    let tick: () -> Void
    let open: () -> Void
    let skip: () -> Void
    let raise: () -> Void

    private var recipe: Recipe? { store.recipe(task.recipeId) }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: tick) {
                Image(systemName: task.state == .done ? "checkmark.circle.fill" : (task.state == .skipped ? "minus.circle" : "circle"))
                    .font(.system(size: 28))
                    .foregroundStyle(task.state == .done ? Theme.ok : Theme.muted)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(task.state == .skipped)
            .accessibilityLabel(task.state == .done ? "Done. Tap to undo" : "Mark done")
            .sensoryFeedback(.success, trigger: task.state == .done)

            Button(action: open) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                    if task.state == .skipped {
                        Text("Skipped · \(task.skipReason ?? "")").font(.footnote).foregroundStyle(Theme.bad)
                    } else if let r = recipe, let y = RecipeText.yieldText(r, store: store, batches: 1) {
                        Text("1 batch = \(y)").font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(task.recipeId == nil)

            if task.state == .todo {
                Menu {
                    Button { skip() } label: { Label("Skip…", systemImage: "forward") }
                    Button { raise() } label: { Label("Raise issue", systemImage: "exclamationmark.bubble") }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3).foregroundStyle(Theme.muted).frame(width: 44, height: 44)
                }
                .accessibilityLabel("More actions")
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .opacity(task.state == .todo ? 1 : 0.55)
        .contextMenu {
            if task.state == .todo {
                Button { skip() } label: { Label("Skip…", systemImage: "forward") }
                Button { raise() } label: { Label("Raise issue", systemImage: "exclamationmark.bubble") }
            }
        }
    }

    private var title: String {
        let name = recipe?.name ?? task.title ?? task.customText ?? "Task"
        if let b = task.batches, task.recipeId != nil { return "\(name) · \(b.formatted()) batch" }
        return name
    }
}

/// Cook view: the recipe with every quantity multiplied by the planned batches (SPEC §10.5).
struct CookView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let task: PrepTaskDoc

    var body: some View {
        let recipe = store.recipe(task.recipeId)
        let batches = task.batches ?? 1
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("COOK VIEW · \(task.section.code)").font(.footnote.weight(.bold)).tracking(0.6)
                        .foregroundStyle(Theme.section(task.section))
                    Text(recipe?.name ?? task.title ?? "Recipe").font(.largeTitle.bold())
                    if let r = recipe {
                        Text("× \(batches.formatted()) batches\(RecipeText.yieldText(r, store: store, batches: batches).map { " → \($0)" } ?? "")")
                            .font(.headline)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .foregroundStyle(Theme.onApp)
                            .background(Theme.section(task.section), in: Capsule())
                        if let notes = r.notes, !notes.isEmpty {
                            Text(notes).font(.body).padding(12).frame(maxWidth: .infinity, alignment: .leading).card()
                        }
                        VStack(spacing: 0) {
                            ForEach(Array(store.recipeBook.scaled(r.id ?? "", batches: batches).enumerated()), id: \.offset) { i, ing in
                                let item = store.item(ing.itemId)
                                HStack {
                                    Text(item?.name ?? "Deleted item").font(.system(size: 19, weight: .semibold))
                                    Spacer()
                                    Text("\(ing.qty.formatted()) \(item?.unit ?? "")").font(.system(size: 19, weight: .bold)).monospacedDigit()
                                }
                                .padding(.horizontal, 14).padding(.vertical, 12)
                                .overlay(alignment: .top) { if i > 0 { Rectangle().fill(Theme.line).frame(height: 1) } }
                            }
                        }
                        .card()
                    }
                }
                .padding(Theme.margin)
            }
            .background(Theme.bg)
            .safeAreaInset(edge: .bottom) {
                if task.state == .todo {
                    Button("Mark done") { writer.setTaskDone(task, true); dismiss() }
                        .buttonStyle(.main).padding(.horizontal, Theme.margin)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}

struct SkipTaskView: View {
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss
    let task: PrepTaskDoc
    @State private var reason = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("e.g. No brisket delivered", text: $reason, axis: .vertical)
                } header: {
                    Text("Why skip \(task.title ?? "this task")?")
                }
            }
            .navigationTitle("Skip task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Skip") { writer.skipTask(task, reason: reason); dismiss() }
                        .disabled(reason.collapsingSpaces().isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Raise issue (SPEC §10.5): type, note, optional photo → Owners see it.
struct RaiseIssueView: View {
    @Environment(SessionStore.self) private var session
    @Environment(StockWriter.self) private var writer
    @Environment(SyncMonitor.self) private var sync
    @Environment(\.dismiss) private var dismiss
    let task: PrepTaskDoc
    @State private var type: PrepIssueType?
    @State private var note = ""
    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(task.title ?? "Prep task").font(.headline)
                    ForEach(PrepIssueType.allCases) { t in
                        Button { type = t } label: {
                            Text(t.label)
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .foregroundStyle(type == t ? Theme.onApp : Theme.ink)
                                .background(type == t ? Theme.app : Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(type == t ? Theme.app : Theme.line, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(type == t ? .isSelected : [])
                    }
                    TextField("Short note, e.g. Out of fish sauce", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12).card()
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        if let image {
                            Image(uiImage: image).resizable().scaledToFill().frame(height: 120).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            Label("Photo (optional)", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    Text("The Owner gets a notification and sees it in their day status.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                .padding(Theme.margin)
            }
            .background(Theme.bg)
            .safeAreaInset(edge: .bottom) {
                Button("Send") { send() }.buttonStyle(.main).padding(.horizontal, Theme.margin).disabled(type == nil)
            }
            .navigationTitle("Raise issue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onChange(of: pickerItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) { image = UIImage(data: data) }
                }
            }
        }
    }

    private func send() {
        guard let type else { return }
        let issueId = writer.raiseIssue(task: task, type: type, note: note, photoPath: nil)
        if let image, let data = Photos.jpeg(image, maxLongEdge: 1200), let rid = session.restaurantId {
            let path = "restaurants/\(rid)/issues/\(issueId).jpg"
            let writer = writer
            Photos.upload(data, to: path, sync: sync) { writer.setIssuePhoto(issueId: issueId, path: path) }
        }
        dismiss()
    }
}

/// Open prep issues (Owner): resolve them.
struct IssuesView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if store.openIssues.isEmpty {
                    Text("No open issues.").foregroundStyle(Theme.muted)
                }
                ForEach(store.openIssues) { issue in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(issue.taskTitle) · \(issue.type.label)").font(.headline)
                        if let note = issue.note, !note.isEmpty { Text(note) }
                        if let path = issue.photoPath {
                            ItemPhotoView(path: path, name: "!", section: .boh, size: 120, corner: 12)
                        }
                        HStack {
                            if let by = issue.raisedBy, let at = issue.raisedAt {
                                WhoWhenLabel(name: store.member(by)?.name ?? "Someone", date: at)
                            }
                            Spacer()
                            Button("Resolved") { writer.resolveIssue(issue) }
                                .buttonStyle(SmallButtonStyle(background: Theme.okSoft, foreground: Theme.ok))
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Prep issues")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// Every raw ingredient the plan needs vs on hand: Short (red), OK (green), No count (muted).
struct IngredientCheckView: View {
    @Environment(RestaurantStore.self) private var store
    let plan: [String: Qty]
    let day: DayCounts?

    var body: some View {
        let check = store.recipeBook.ingredientCheck(plan: plan) { day?.onHand($0) }
        if !check.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("Ingredient check").font(.headline).padding(14)
                ForEach(check, id: \.itemId) { need in
                    let item = store.item(need.itemId)
                    Divider().overlay(Theme.line)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item?.name ?? need.itemId).font(.subheadline.weight(.semibold))
                            Text("Need \(need.need.formatted()) \(item?.unit ?? "") · Have \(need.have?.formatted() ?? "–")")
                                .font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
                        }
                        Spacer()
                        switch need.status {
                        case .ok: Text("OK").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ok)
                        case .short(let q): Text("Short \(q.formatted()) \(item?.unit ?? "")").font(.subheadline.weight(.bold)).foregroundStyle(Theme.bad)
                        case .noCount: Text("No count").font(.subheadline).foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
            }
            .card()
        }
    }
}
