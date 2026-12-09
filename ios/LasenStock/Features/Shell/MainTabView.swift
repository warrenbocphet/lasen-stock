import SwiftUI
import LasenCore

/// Tab bar: Count, Order, Prep, Kitchen, and Cost for the Owner (SPEC §10 Navigation).
/// Tabs are decided once per session and never change while the app is open.
struct MainTabView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @State private var router: AppRouter
    @State private var orders: OrderModel
    @State private var prep: PrepModel

    init(uid: String, store: RestaurantStore, calendar: TradingDayCalendar) {
        _router = State(initialValue: AppRouter(uid: uid))
        _orders = State(initialValue: OrderModel(store: store, calendar: calendar))
        _prep = State(initialValue: PrepModel(store: store, calendar: calendar))
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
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
        .environment(orders)
        .environment(prep)
        .onAppear { orders.refresh(); prep.refresh() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { orders.refresh(); prep.refresh() } }
        .onChange(of: session.restaurant?.tradingCalendar) { _, cal in
            if let cal { orders.calendar = cal; orders.refresh(); prep.calendar = cal; prep.refresh() }
        }
        .task(id: orders.baseDate) { orders.loadBase() }
        .task(id: orders.reminderSignature) {
            // Debounce: counts arrive in bursts while people count.
            try? await Task.sleep(for: .seconds(2))
            guard orders.isLoaded else { return }
            let plans = OrderReminders.plan(groups: orders.groups(), sends: orders.sends, now: Date(),
                                            timeZone: orders.calendar.timeZone)
            await OrderReminders.schedule(plans, enabled: session.member?.notificationPrefs?["orderCutoff"] ?? true)
        }
        .onDisappear { orders.stop(); prep.stop() }
        #if DEBUG
        .onAppear {
            // Test hook for simulator screenshots: LASEN_TEST_TAB=kitchen etc.
            if let t = ProcessInfo.processInfo.environment["LASEN_TEST_TAB"].flatMap(AppTab.init(rawValue:)) { router.tab = t }
            if let s = ProcessInfo.processInfo.environment["LASEN_TEST_SECTION"].flatMap(StockSection.init(rawValue:)) { router.section = s }
        }
        #endif
    }
}
