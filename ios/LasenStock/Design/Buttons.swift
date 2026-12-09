import SwiftUI

/// Full-width capsule main button, 56 pt tall, in thumb reach (spec §11).
struct MainButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        MainButtonBody(configuration: configuration, kind: kind)
    }

    private struct MainButtonBody: View {
        let configuration: Configuration
        let kind: Kind
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 56)
                .padding(.horizontal, 16)
                .foregroundStyle(foreground)
                .background(background, in: Capsule())
                .opacity(configuration.isPressed ? 0.8 : 1)
                .contentShape(Capsule())
        }

        private var foreground: Color {
            guard isEnabled else { return Theme.muted }
            switch kind {
            case .primary: return Theme.onApp
            case .secondary: return Theme.app
            case .destructive: return .white
            }
        }

        private var background: Color {
            guard isEnabled else { return Theme.fill }
            switch kind {
            case .primary: return Theme.app
            case .secondary: return Theme.appSoft
            case .destructive: return Theme.bad
            }
        }
    }
}

extension ButtonStyle where Self == MainButtonStyle {
    static var main: MainButtonStyle { MainButtonStyle() }
    static var mainSecondary: MainButtonStyle { MainButtonStyle(kind: .secondary) }
    static var mainDestructive: MainButtonStyle { MainButtonStyle(kind: .destructive) }
}

/// Small rounded button (12 pt corners), e.g. "It's right", "Back to today".
struct SmallButtonStyle: ButtonStyle {
    var background: Color = Theme.surface
    var foreground: Color = Theme.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Round glass person button at the top right of every main screen. Opens Settings.
struct PersonButton: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        Button {
            router.showSettings = true
        } label: {
            Image(systemName: "person")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel("Account and settings")
    }
}
