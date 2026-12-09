import SwiftUI

@main
struct LasenStockApp: App {
    @State private var sync: SyncMonitor
    @State private var session: SessionStore

    init() {
        Backend.configure()
        let sync = SyncMonitor()
        _sync = State(initialValue: sync)
        _session = State(initialValue: SessionStore(sync: sync))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(sync)
                .environment(session)
                .tint(Theme.app)
                .onAppear { session.start() }
                .onOpenURL { session.handle(url: $0) }
        }
    }
}
