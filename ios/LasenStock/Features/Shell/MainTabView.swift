import SwiftUI
import LasenCore

/// Tab bar: Count, Order, Prep, Kitchen, and Cost for the Owner (SPEC §10 Navigation).
/// Tabs are decided once per session and never change while the app is open.
struct MainTabView: View {
    @Environment(SessionStore.self) private var session
    @State private var router: AppRouter
    @SceneStorage("selectedTab") private var tab: AppTab = .count

    init(uid: String) {
        _router = State(initialValue: AppRouter(uid: uid))
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $tab) {
            Tab("Count", systemImage: "checklist", value: AppTab.count) { CountHomeView() }
            Tab("Order", systemImage: "cart", value: AppTab.order) { OrderHomeView() }
            Tab("Prep", systemImage: "list.bullet.clipboard", value: AppTab.prep) { PrepHomeView() }
            Tab("Kitchen", systemImage: "book.closed", value: AppTab.kitchen) { KitchenHomeView() }
            if session.permissions.canSeeCostTab {
                Tab("Cost", systemImage: "chart.bar", value: AppTab.cost) { CostHomeView() }
            }
        }
        .tint(Theme.app)
        .sheet(isPresented: $router.showSettings) {
            SettingsView()
        }
        .environment(router)
        #if DEBUG
        .onAppear {
            // Test hook for simulator screenshots: LASEN_TEST_TAB=kitchen etc.
            if let t = ProcessInfo.processInfo.environment["LASEN_TEST_TAB"].flatMap(AppTab.init(rawValue:)) { tab = t }
            if let s = ProcessInfo.processInfo.environment["LASEN_TEST_SECTION"].flatMap(StockSection.init(rawValue:)) { router.section = s }
        }
        #endif
    }
}
