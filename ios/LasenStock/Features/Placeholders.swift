import SwiftUI
import FirebaseFirestore

// Tabs whose features arrive in later milestones (SPEC §15).
// Each shows the real header so navigation, sync status and Settings can be tested now.

struct OrderHomeView: View {
    var body: some View {
        ComingLaterScreen(title: "Order", systemImage: "cart",
                          message: "The order list, grouped by supplier with Send and Copy, comes in milestone 4.")
    }
}

struct PrepHomeView: View {
    var body: some View {
        ComingLaterScreen(title: "Prep", systemImage: "list.bullet.clipboard",
                          message: "Today's prep and Plan for tomorrow come in milestone 5.")
    }
}

/// Owner only. For now it proves the Owner can read prices (Staff never can: see firestore.rules).
struct CostHomeView: View {
    @Environment(RestaurantStore.self) private var store
    @State private var pricedItems: Int?
    @State private var listener: ListenerRegistration?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: "Cost")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Prices on file")
                            .font(.footnote.weight(.semibold))
                            .textCase(.uppercase)
                            .foregroundStyle(Theme.muted)
                        Text(pricedItems.map { "\($0) of \(store.items.count) items have a price" } ?? "Loading…")
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .card()
                    EmptyStateView(systemImage: "chart.bar", title: "Coming later",
                                   message: "Food cost, prices, price updates and Expected vs actual come in milestone 7.")
                }
                .screenPadding()
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear {
            guard listener == nil else { return }
            listener = store.ref.collection("prices").addSnapshotListener { snap, _ in
                let n = snap?.documents.count
                Task { @MainActor in pricedItems = n }
            }
        }
        .onDisappear {
            listener?.remove()
            listener = nil
        }
    }
}

struct ComingLaterScreen: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: title)
                    EmptyStateView(systemImage: systemImage, title: "Coming later", message: message)
                        .padding(.top, 40)
                }
                .screenPadding()
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
