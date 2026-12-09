import SwiftUI
import LasenCore

enum CountKind: String, CaseIterable, Identifiable {
    case opening, closing
    var id: String { rawValue }
    var title: String { self == .opening ? "Opening" : "Closing" }
}

/// Count tab. Milestone 1: the real header (day, Opening/Closing, FOH/BOH, search)
/// over a read-only list of the synced items. Counting arrives in milestone 3.
struct CountHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(AppRouter.self) private var router
    @SceneStorage("count.kind") private var kind: CountKind = .closing
    @State private var query = ""

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: kind.title) {
                        Text("Today · \(today.short)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.app)
                    }
                    Picker("Count", selection: $kind) {
                        ForEach(CountKind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    SectionSwitch(selection: $router.section)
                    SearchField(text: $query)

                    MessageBox(notice: Notice(
                        text: "Counting comes in the next build. This list shows the items synced from the database.",
                        tone: .neutral))

                    ItemListByCategory(section: router.section, query: query)
                }
                .screenPadding()
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var today: LocalDate {
        (session.restaurant?.tradingCalendar ?? TradingDayCalendar()).tradingDate(at: .now)
    }
}

/// Items grouped by category in the owner's order. Shared by Count (for now) and Kitchen › Items.
struct ItemListByCategory: View {
    @Environment(RestaurantStore.self) private var store
    let section: StockSection
    let query: String

    var body: some View {
        if !store.isLoaded {
            SkeletonRows()
        } else if store.itemCount(in: section) == 0 {
            EmptyStateView(systemImage: "shippingbox", title: "No items yet",
                           message: "Add items in Kitchen › Items.")
        } else {
            let groups = store.categories(in: section)
                .map { ($0, store.items(in: $0, matching: query)) }
                .filter { !$0.1.isEmpty }
            if groups.isEmpty {
                EmptyStateView(systemImage: "magnifyingglass", title: "Nothing found",
                               message: "No \(section.code) item matches “\(query)”.")
            }
            ForEach(groups, id: \.0.id) { category, items in
                VStack(alignment: .leading, spacing: 0) {
                    CategoryHeader(name: category.name, section: section, trailing: "\(items.count)")
                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            ItemSummaryRow(item: item)
                                .overlay(alignment: .top) {
                                    if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                                }
                        }
                    }
                    .card()
                }
                .padding(.top, 4)
            }
        }
    }
}

struct ItemSummaryRow: View {
    @Environment(RestaurantStore.self) private var store
    let item: Item

    var body: some View {
        HStack(spacing: 10) {
            ItemThumb(name: item.name, section: item.section)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name).font(.headline).foregroundStyle(Theme.ink)
                    if item.needsOwnerReview { StatusBadge(kind: .new) }
                }
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        var parts = [item.isCounted ? "Par \(item.parQty.formatted()) \(item.unit)" : "Not counted · \(item.unit)"]
        if let supplier = store.suppliers.first(where: { $0.id == item.supplierId }) {
            parts.append(supplier.name)
        }
        return parts.joined(separator: " · ")
    }
}
