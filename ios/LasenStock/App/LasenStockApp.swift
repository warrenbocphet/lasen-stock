import SwiftUI

@main
struct LasenStockApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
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
                .onOpenURL { url in
                    if url.isFileURL, url.pathExtension.lowercased() == "pdf" {
                        let access = url.startAccessingSecurityScopedResource()
                        IncomingFiles.pdf = try? Data(contentsOf: url)
                        if access { url.stopAccessingSecurityScopedResource() }
                        NotificationCenter.default.post(name: .incomingPDF, object: nil)
                    } else {
                        session.handle(url: url)
                    }
                }
        }
    }
}

extension Notification.Name {
    static let incomingPDF = Notification.Name("au.lasen.stock.incomingPDF")
}
