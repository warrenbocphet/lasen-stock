import SwiftUI
import LasenCore

/// Chooses between Sign in, loading and the main app.
/// Files opened into the app before the main screen exists are parked here.
@MainActor
enum IncomingFiles {
    static var pdf: Data?
}

struct RootView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        @Bindable var session = session
        Group {
            switch session.phase {
            case .starting, .loading:
                LoadingView()
            case .signedOut:
                if session.sharedDevice != nil { PinLockView() } else { SignInView() }
            case .failed(let message):
                LoadFailedView(message: message)
            case .ready:
                if let store = session.store, let writer = session.writer, let uid = session.uid {
                    MainTabView(uid: uid, store: store, calendar: session.restaurant?.tradingCalendar ?? TradingDayCalendar())
                        .environment(store)
                        .environment(writer)
                        .id(uid)
                } else {
                    LoadingView()
                }
            }
        }
        .fullScreenCover(item: Binding(
            get: { session.pendingPasswordCode.map(PasswordCode.init) },
            set: { session.pendingPasswordCode = $0?.code }
        )) { code in
            SetPasswordView(code: code.code)
        }
    }
}

private struct PasswordCode: Identifiable {
    let code: String
    var id: String { code }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image("LasenLogo")
                .resizable()
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            ProgressView()
            Text("Getting your restaurant ready…")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
    }
}

private struct LoadFailedView: View {
    @Environment(SessionStore.self) private var session
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            EmptyStateView(systemImage: "wifi.slash", title: "Can’t load yet", message: message,
                           buttonTitle: "Try again") { session.retryLoading() }
            Button("Sign out") { session.signOut() }
                .foregroundStyle(Theme.app)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
    }
}
