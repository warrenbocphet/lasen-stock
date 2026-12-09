#if DEBUG
import SwiftUI
import LasenCore

/// Debug-only page showing every shared component, for checking light/dark mode and Dynamic Type.
struct ComponentGalleryView: View {
    @State private var section: StockSection = .boh
    @State private var value: Qty? = nil
    @State private var prefilledValue: Qty? = Qty(3)
    @State private var query = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                group("Section switch") { SectionSwitch(selection: $section) }
                group("Stepper") {
                    HStack {
                        Text("Not counted (− starts from expected 3 kg)").font(.footnote)
                        Spacer()
                        QuantityStepper(value: value, expected: 3, unit: "kg") { value = $0 }
                    }
                    HStack {
                        Text("Pre-filled").font(.footnote)
                        Spacer()
                        QuantityStepper(value: prefilledValue, expected: 3, unit: "can", prefilled: true) { prefilledValue = $0 }
                    }
                }
                group("Progress") { ProgressHeader(section: section, label: "Counted", done: 4, total: 12, note: "Minh is counting too") }
                group("Search") { SearchField(text: $query) }
                group("Category header and row") {
                    CategoryHeader(name: "Frozen Ingredients", section: section, trailing: "3")
                    HStack(spacing: 10) {
                        ItemThumb(name: "Chips", section: section)
                        VStack(alignment: .leading) {
                            Text("Chips").font(.headline)
                            WhoWhenLabel(name: "Linh", date: .now.addingTimeInterval(-130))
                        }
                        Spacer()
                    }
                    .padding(12)
                    .card()
                }
                group("Badges") {
                    FlowRow {
                        StatusBadge(kind: .reading)
                        StatusBadge(kind: .readyToCheck)
                        StatusBadge(kind: .confirmed)
                        StatusBadge(kind: .savedOnly)
                        StatusBadge(kind: .couldntRead)
                        StatusBadge(kind: .new)
                        StatusBadge(kind: .low)
                    }
                    DemoMarker()
                }
                group("Messages") {
                    MessageBox(notice: .wrongPassword)
                    MessageBox(notice: .noConnection)
                    MessageBox(notice: .resetSent("linh@lasen.com.au"))
                }
                group("Buttons") {
                    Button("Finish BOH closing") {}.buttonStyle(.main)
                    Button("Accept all") {}.buttonStyle(.mainSecondary)
                    Button("Delete my account") {}.buttonStyle(.mainDestructive)
                    Button("Confirm 8 lines") {}.buttonStyle(.main).disabled(true)
                    Button("It's right") {}.buttonStyle(SmallButtonStyle())
                }
                group("Sync status") { SyncStatusView() }
                group("Empty state") {
                    EmptyStateView(systemImage: "cart", title: "Nothing to order", message: "Everything is at par.")
                        .card()
                }
                group("Loading") { SkeletonRows(count: 2) }
            }
            .screenPadding()
            .padding(.vertical)
        }
        .background(Theme.bg)
        .navigationTitle("Design components")
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.semibold)).textCase(.uppercase).foregroundStyle(Theme.muted)
            content()
        }
    }
}

/// Simple wrapping row for badges.
private struct FlowRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
#endif
