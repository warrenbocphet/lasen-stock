import SwiftUI
import Charts
import LasenCore

/// Cost tab, Owner only (SPEC §10.9).
struct CostHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(OrderModel.self) private var orders
    @State private var owner: OwnerModel?
    @SceneStorage("cost.tab") private var tab: CostTab = .food
    @State private var period: Period = .weekToDate

    enum CostTab: String, CaseIterable, Identifiable {
        case food, prices, updates, expected, links
        var id: String { rawValue }
        var title: String {
            switch self {
            case .food: "Food cost"
            case .prices: "Prices"
            case .updates: "Price updates"
            case .expected: "Expected vs actual"
            case .links: "Menu links"
            }
        }
    }

    enum Period: Hashable {
        case today, weekToDate, lastWeek, last30

        var title: String {
            switch self {
            case .today: "Today"
            case .weekToDate: "Week to date"
            case .lastWeek: "Last week"
            case .last30: "Last 30 days"
            }
        }

        func range(today: LocalDate) -> ClosedRange<LocalDate> {
            switch self {
            case .today: return today...today
            case .weekToDate: return CostCalculator.weekStart(today)...today
            case .lastWeek:
                let start = CostCalculator.weekStart(today).adding(days: -7)
                return start...start.adding(days: 6)
            case .last30: return today.adding(days: -29)...today
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: "Cost") {
                        Menu {
                            ForEach([Period.today, .weekToDate, .lastWeek, .last30], id: \.self) { p in
                                Button(p.title) { period = p }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(period.title)
                                Image(systemName: "chevron.down").font(.caption.weight(.bold))
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.app)
                            .frame(minHeight: 44)
                        }
                    }
                    squareLine
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(CostTab.allCases) { t in
                                Button(t.title) { tab = t }
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14).frame(minHeight: 36)
                                    .foregroundStyle(tab == t ? Theme.onApp : Theme.ink)
                                    .background(tab == t ? Theme.app : Theme.fill, in: Capsule())
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    if let owner {
                        switch tab {
                        case .food: FoodCostView(owner: owner)
                        case .prices: PricesView(owner: owner)
                        case .updates: PriceUpdatesView(owner: owner)
                        case .expected: ExpectedVsActualView(owner: owner) { tab = .links }
                        case .links: MenuLinksView(owner: owner)
                        }
                    }
                }
                .screenPadding()
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear {
            guard owner == nil, session.permissions.canSeeMoney else { return }
            let m = OwnerModel(restaurant: store.ref, range: period.range(today: orders.today))
            m.start()
            owner = m
        }
        .onDisappear { owner?.stop(); owner = nil }
        .onChange(of: period) { _, p in owner?.setRange(p.range(today: orders.today)) }
        .onChange(of: orders.today) { _, t in owner?.setRange(period.range(today: t)) }
    }

    private var squareLine: some View {
        HStack(spacing: 6) {
            Image(systemName: "square.grid.2x2")
            if let r = session.restaurant, r.squareConnected {
                Text(r.squareLastSyncAt.map { "Square synced \(WhoWhen.when($0, now: .now))" } ?? "Square connected · not synced yet")
            } else {
                Text("Square not connected · Settings › Square")
            }
        }
        .font(.footnote).foregroundStyle(Theme.muted)
    }
}

// MARK: - Shared helpers

@MainActor
private func costItems(_ store: RestaurantStore) -> [CostItem] {
    let packaging = Set(store.categories.filter { $0.isPackaging == true }.compactMap(\.id))
    return store.items.compactMap { i in
        i.id.map { CostItem(id: $0, section: i.section, isPackaging: packaging.contains(i.categoryId), isCounted: i.isCounted) }
    }
}

private func pct(_ value: Qty, _ sales: Qty?) -> String {
    CostCalculator.percent(value, of: sales).map { String(format: "%.1f%%", $0) } ?? "–"
}

// MARK: - Food cost

struct FoodCostView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    let owner: OwnerModel
    @State private var selected: LocalDate?
    @State private var salesText = ""

    private var target: Double { session.restaurant?.foodCostTargetPct ?? 31 }

    var body: some View {
        let pricing = owner.pricing(store.recipeBook)
        let items = costItems(store)
        let costs = owner.days.map { CostCalculator.day(owner.day($0), items: items, pricing: pricing) }
        let shown = selected.flatMap { s in costs.first { $0.date == s } }
        let sum = shown.map { (byBucket: $0.byBucket, lines: $0.lines) } ?? CostCalculator.sum(costs)
        let food = (sum.byBucket[.kitchen] ?? .zero) + (sum.byBucket[.bar] ?? .zero)
        let sales = selected.map { owner.sales(on: $0) } ?? owner.totalSales

        VStack(alignment: .leading, spacing: 12) {
            if !owner.countsLoaded {
                SkeletonRows(count: 3)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selected?.short ?? "Food & drink cost").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                    Text(food.money()).font(.system(size: 40, weight: .bold)).monospacedDigit()
                    if let s = sales {
                        Text("\(Text(pct(food, s)).bold()) of sales (\(s.money()) ex GST)")
                            .font(.subheadline)
                            .foregroundStyle((CostCalculator.percent(food, of: s) ?? 0) > target ? Theme.bad : Theme.ink)
                    } else {
                        Text("No sales yet for this period").font(.subheadline).foregroundStyle(Theme.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).card()

                if costs.count > 1 { chart(costs) }

                if session.restaurant?.squareConnected != true { manualSales }

                breakdown(sum.byBucket, sales: sales)
                warnings(shown.map { [$0] } ?? costs)
                usageList(sum.lines)
            }
        }
    }

    private func chart(_ costs: [DayCost]) -> some View {
        Chart(costs, id: \.date) { c in
            let over = (CostCalculator.percent(c.foodCost, of: owner.sales(on: c.date)) ?? 0) > target
            BarMark(x: .value("Day", c.date.short), y: .value("Cost", c.foodCost.doubleValue))
                .foregroundStyle(c.date == selected ? Theme.app : (over ? Theme.bad : Theme.section(.boh)))
                .cornerRadius(4)
        }
        .chartYAxis { AxisMarks(position: .leading) { AxisGridLine(); AxisValueLabel() } }
        .chartXAxis { AxisMarks { v in AxisValueLabel { if let s = v.as(String.self) { Text(String(s.prefix(3))) } } } }
        .chartOverlay { proxy in
            GeometryReader { _ in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onTapGesture { location in
                        if let label: String = proxy.value(atX: location.x), let c = costs.first(where: { $0.date.short == label }) {
                            selected = selected == c.date ? nil : c.date
                        }
                    }
            }
        }
        .frame(height: 160)
        .padding(14).card()
        .accessibilityLabel("Daily food cost chart. Tap a day for its detail.")
    }

    private var manualSales: some View {
        let day = selected ?? owner.range.upperBound
        return HStack {
            Text("Sales \(day == owner.range.upperBound ? "today" : day.short) (ex GST)").font(.subheadline)
            Spacer()
            Text("$").foregroundStyle(Theme.muted)
            TextField(owner.sales(on: day).map { QtyInput.text($0) } ?? "0", text: $salesText)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 100)
                .onSubmit { writer.setManualSales(date: day, QtyInput.parse(salesText)); salesText = "" }
            Button("Save") { writer.setManualSales(date: day, QtyInput.parse(salesText)); salesText = "" }
                .buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
                .disabled(QtyInput.parse(salesText) == nil)
        }
        .padding(14).card()
    }

    private func breakdown(_ byBucket: [CostBucket: Qty], sales: Qty?) -> some View {
        let total = byBucket.values.reduce(Qty.zero, +)
        return VStack(spacing: 0) {
            ForEach(CostBucket.allCases, id: \.self) { b in
                row(b.label, byBucket[b] ?? .zero, sales)
                Divider().overlay(Theme.line)
            }
            row("Total incl. packaging", total, sales, bold: true)
        }
        .card()
    }

    private func row(_ label: String, _ value: Qty, _ sales: Qty?, bold: Bool = false) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value.money()).monospacedDigit()
            Text(pct(value, sales)).monospacedDigit().foregroundStyle(Theme.muted).frame(width: 60, alignment: .trailing)
        }
        .font(bold ? .subheadline.weight(.bold) : .subheadline)
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    @ViewBuilder
    private func warnings(_ days: [DayCost]) -> some View {
        let noPrice = Set(days.flatMap(\.noPrice)), negative = Set(days.flatMap(\.negativeUsage)), notCounted = Set(days.flatMap(\.notCounted))
        if !noPrice.isEmpty || !negative.isEmpty || !notCounted.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("Check", systemImage: "exclamationmark.triangle").font(.headline).foregroundStyle(Theme.bad)
                if !noPrice.isEmpty { warning("No price", noPrice) }
                if !negative.isEmpty { warning("Stock went up: check invoices", negative) }
                if !notCounted.isEmpty { warning("Priced but not counted", notCounted) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.badSoft, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
    }

    private func warning(_ title: String, _ ids: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title) · \(ids.count)").font(.subheadline.weight(.semibold))
            Text(ids.compactMap { store.item($0)?.name }.sorted().prefix(8).joined(separator: ", ") + (ids.count > 8 ? "…" : ""))
                .font(.footnote).foregroundStyle(Theme.ink)
        }
    }

    private func usageList(_ lines: [UsageLine]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Usage × price · highest first").font(.headline).padding(14)
            ForEach(lines.prefix(60), id: \.itemId) { l in
                let item = store.item(l.itemId)
                Divider().overlay(Theme.line)
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item?.name ?? l.itemId).font(.subheadline.weight(.semibold))
                        Text("\(item?.section.code ?? "") · \(l.used.formatted()) \(item?.unit ?? "") × \(l.unitPrice.money())")
                            .font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
                    }
                    Spacer()
                    Text(l.value.money()).font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(l.value < .zero ? Theme.bad : Theme.ink)
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
            }
            if lines.isEmpty {
                Text("No usage yet. Usage = opening + deliveries − closing.").font(.footnote).foregroundStyle(Theme.muted).padding(14)
            }
        }
        .card()
    }
}

// MARK: - Prices

struct PricesView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(AppRouter.self) private var router
    let owner: OwnerModel
    @State private var query = ""

    var body: some View {
        @Bindable var router = router
        let pricing = owner.pricing(store.recipeBook)
        VStack(alignment: .leading, spacing: 12) {
            SectionSwitch(selection: $router.section)
            SearchField(text: $query)
            ForEach(store.categories(in: router.section)) { cat in
                let items = store.items(in: cat, matching: query)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        CategoryHeader(name: cat.name, section: router.section)
                        VStack(spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                                PriceRow(item: item, entered: owner.prices[item.id ?? ""],
                                         calculated: pricing.unitCost(item.id ?? "").flatMap { $0.source == .recipe ? $0.price : nil }) { p in
                                    if let id = item.id { writer.setPrice(itemId: id, p) }
                                }
                                .overlay(alignment: .top) { if i > 0 { Rectangle().fill(Theme.line).frame(height: 1) } }
                            }
                        }
                        .card()
                    }
                }
            }
        }
    }
}

private struct PriceRow: View {
    let item: Item
    let entered: Qty?
    let calculated: Qty?
    let save: (Qty?) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Text(item.name).font(.subheadline)
            Spacer()
            if entered == nil && calculated == nil && !focused && text.isEmpty {
                Text("No price").font(.footnote.weight(.semibold)).foregroundStyle(Theme.bad)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.bad, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                    .onTapGesture { focused = true }
            }
            Text("$").foregroundStyle(Theme.muted)
            TextField(calculated.map { QtyInput.text($0, locale: .current) } ?? "–", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .italic(entered == nil && calculated != nil)
                .frame(width: 70)
                .focused($focused)
                .onSubmit(commit)
                .onChange(of: focused) { _, f in if !f { commit() } }
            Text("/\(item.unit)").font(.footnote).foregroundStyle(Theme.muted).frame(width: 52, alignment: .leading)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .onAppear { text = QtyInput.text(entered) }
        .onChange(of: entered) { _, e in if !focused { text = QtyInput.text(e) } }
        .accessibilityLabel("\(item.name) price per \(item.unit)")
    }

    private func commit() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let new = trimmed.isEmpty ? nil : QtyInput.parse(trimmed)
        if trimmed.isEmpty || new != nil, new != entered { save(new) }
    }
}

// MARK: - Price updates

struct PriceUpdatesView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    let owner: OwnerModel
    @State private var applying: String?

    var body: some View {
        let pricing = owner.pricing(store.recipeBook)
        let used = CostCalculator.sum(owner.days.map { CostCalculator.day(owner.day($0), items: costItems(store), pricing: pricing) })
            .lines.reduce(into: [String: Qty]()) { $0[$1.itemId] = $1.used }
        let start = TradingDayCalendar().start(of: owner.range.lowerBound)
        let inPeriod = owner.priceChanges.filter { ($0.changedAt ?? .distantPast) >= start }
        let rises = WhatWentUp.rises(inPeriod.map(\.record), used: used)
        VStack(alignment: .leading, spacing: 12) {
            if !owner.pendingInvoices.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Waiting for you").font(.headline).padding(14)
                    ForEach(owner.pendingInvoices) { inv in
                        Divider().overlay(Theme.line)
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(inv.title).font(.subheadline.weight(.semibold))
                                Text("Confirmed by \(store.member(inv.confirmedBy)?.name ?? "staff") · \(inv.deliveryTradingDate.short)")
                                    .font(.footnote).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            NavigationLink("Review") { InvoiceReviewView(invoiceId: inv.id ?? "") }
                                .buttonStyle(SmallButtonStyle(background: Theme.appSoft, foreground: Theme.app))
                            Button("Apply prices") { Task { await apply(inv) } }
                                .buttonStyle(SmallButtonStyle(background: Theme.app, foreground: Theme.onApp))
                                .disabled(applying == inv.id)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 8)
                    }
                }
                .card()
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("What went up").font(.headline).padding(14)
                if rises.isEmpty {
                    Text("No price rises in this period.").font(.footnote).foregroundStyle(Theme.muted).padding([.horizontal, .bottom], 14)
                }
                ForEach(rises, id: \.itemId) { r in
                    Divider().overlay(Theme.line)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(store.item(r.itemId)?.name ?? r.itemId).font(.subheadline.weight(.semibold))
                            Text([r.supplierName, String(format: "+%.1f%%", r.pct)].compactMap { $0 }.joined(separator: " · "))
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Text("+\(r.addedCost.money())").font(.subheadline.weight(.bold)).foregroundStyle(Theme.bad).monospacedDigit()
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
            }
            .card()
            let byInvoice = Dictionary(grouping: owner.priceChanges.prefix(100), by: { $0.invoiceId ?? "manual" })
            VStack(alignment: .leading, spacing: 0) {
                Text("Recent price changes").font(.headline).padding(14)
                ForEach(byInvoice.keys.sorted { (byInvoice[$0]?.first?.changedAt ?? .distantPast) > (byInvoice[$1]?.first?.changedAt ?? .distantPast) }, id: \.self) { key in
                    let changes = byInvoice[key] ?? []
                    Divider().overlay(Theme.line)
                    DisclosureGroup {
                        ForEach(changes) { c in
                            let item = store.item(c.itemId)
                            Text("\(item?.name ?? c.itemId): \(PriceText.change(current: c.oldPrice, new: c.newPrice, unit: item?.unit ?? "", pct: nil))")
                                .font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } label: {
                        Text("\(changes.first?.supplierName ?? "Invoice") · \(changes.first?.changedAt.map { WhoWhen.when($0, now: .now) } ?? "") · \(changes.count) \(changes.count == 1 ? "price" : "prices")")
                            .font(.subheadline)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                }
                if byInvoice.isEmpty {
                    Text("Price changes from confirmed invoices show here.").font(.footnote).foregroundStyle(Theme.muted).padding([.horizontal, .bottom], 14)
                }
            }
            .card()
        }
    }

    private func apply(_ inv: InvoiceDoc) async {
        guard let id = inv.id else { return }
        applying = id
        defer { applying = nil }
        let ref = store.ref
        let lines = (try? await ref.collection("invoiceLines").whereField("invoiceId", isEqualTo: id).getDocuments())?
            .documents.compactMap { try? $0.data(as: InvoiceLineDoc.self) } ?? []
        let prices = (try? await ref.collection("invoicePrices").whereField("invoiceId", isEqualTo: id).getDocuments())?
            .documents.compactMap { try? $0.data(as: InvoicePriceDoc.self) } ?? []
        writer.applyInvoicePrices(inv, lines: lines, prices: prices)
    }
}

// MARK: - Expected vs actual

struct ExpectedVsActualView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    let owner: OwnerModel
    let openLinks: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if session.restaurant?.squareConnected != true {
                EmptyStateView(systemImage: "square.grid.2x2", title: "Connect Square first",
                               message: "Expected use comes from dishes sold in Square × their recipes. Connect Square in Settings.")
            } else {
                let pricing = owner.pricing(store.recipeBook)
                let soldMap = owner.sold.reduce(into: [String: Qty]()) { $0[$1.menuItemId, default: .zero] = $0[$1.menuItemId, default: .zero] + $1.qty }
                let sold = soldMap.map { SoldItem(menuItemId: $0.key, qty: $0.value) }
                let expected = ExpectedUsage.expected(sold: sold, links: owner.links, book: store.recipeBook)
                let actual = CostCalculator.sum(owner.days.map { CostCalculator.day(owner.day($0), items: costItems(store), pricing: pricing) })
                    .lines.reduce(into: [String: Qty]()) { $0[$1.itemId] = $1.used }
                let rows = ExpectedUsage.compare(expected: expected, actual: actual.filter { store.recipeBook.isRaw($0.key) }, pricing: pricing)
                let unlinked = owner.menu.filter { $0.linkedRecipeId == nil }.count
                Text("Expected = dishes sold in Square × their recipes. Actual = opening + deliveries − closing.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                if unlinked > 0 {
                    Button(action: openLinks) {
                        Label("\(unlinked) menu items not linked · fix in Menu links", systemImage: "link.badge.plus")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.bad)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(rows.prefix(80), id: \.itemId) { r in
                        let item = store.item(r.itemId)
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item?.name ?? r.itemId).font(.subheadline.weight(.semibold))
                                Text("expected \(r.expected.formatted()) \(item?.unit ?? "") · actual \(r.actual?.formatted() ?? "–")")
                                    .font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 1) {
                                if let d = r.difference {
                                    Text("\(d > .zero ? "+" : "")\(d.formatted()) \(item?.unit ?? "")").font(.subheadline.weight(.bold))
                                        .foregroundStyle(d > .zero ? Theme.bad : Theme.ink)
                                }
                                if let v = r.differenceValue { Text(v.money()).font(.footnote).foregroundStyle(Theme.muted) }
                            }
                            .monospacedDigit()
                        }
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        Divider().overlay(Theme.line)
                    }
                    if rows.isEmpty {
                        Text("No sales or usage in this period yet.").font(.footnote).foregroundStyle(Theme.muted).padding(14)
                    }
                }
                .card()
            }
        }
    }
}

// MARK: - Menu links

struct MenuLinksView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    let owner: OwnerModel
    @State private var linking: SquareMenuDoc?

    static let notFood = "-"

    var body: some View {
        let unlinked = owner.menu.filter { $0.linkedRecipeId == nil }
        let linked = owner.menu.filter { $0.linkedRecipeId != nil }
        VStack(alignment: .leading, spacing: 12) {
            if session.restaurant?.squareConnected != true && owner.menu.isEmpty {
                EmptyStateView(systemImage: "link", title: "No menu yet",
                               message: "Menu items appear here after Square is connected and synced.")
            }
            if !unlinked.isEmpty {
                Label("\(unlinked.count) menu items not linked", systemImage: "exclamationmark.triangle")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.bad)
            }
            VStack(spacing: 0) {
                ForEach(unlinked + linked) { m in
                    Button { linking = m } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(m.name + (m.isModifier == true ? " (modifier)" : "")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                Text(linkText(m)).font(.footnote).foregroundStyle(m.linkedRecipeId == nil ? Theme.bad : Theme.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Theme.line)
                }
            }
            .card()
        }
        .sheet(item: $linking) { m in
            NavigationStack {
                List {
                    Button("Not a food item (drinks from stock, gift cards…)") { link(m, Self.notFood) }
                    if m.linkedRecipeId != nil { Button("Remove link", role: .destructive) { link(m, nil) } }
                    ForEach(StockSection.allCases) { s in
                        Section(s.code) {
                            ForEach(store.recipes(in: s)) { r in
                                Button(r.name) { link(m, r.id) }
                            }
                        }
                    }
                }
                .navigationTitle(m.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { linking = nil } } }
            }
        }
    }

    private func linkText(_ m: SquareMenuDoc) -> String {
        guard let r = m.linkedRecipeId else { return "Not linked" }
        if r == Self.notFood { return "Not a food item" }
        return "→ \(store.recipe(r)?.name ?? "deleted recipe")"
    }

    private func link(_ m: SquareMenuDoc, _ recipeId: String?) {
        if let id = m.id { writer.linkMenuItem(id, recipeId: recipeId) }
        linking = nil
    }
}
