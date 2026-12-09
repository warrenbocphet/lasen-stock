import SwiftUI
import LasenCore

/// Colour tokens from the design handoff (SPEC §11). Light/dark values live in
/// Assets.xcassets/Colors. FOH and BOH are separate tokens that currently hold the
/// same colour, so they can be split again later without touching screens.
enum Theme {
    static let bg = Color("bg")
    static let surface = Color("surface")
    static let ink = Color("ink")
    static let muted = Color("muted")
    static let line = Color("line")
    static let fill = Color("fill")
    /// LASEN blue: selected tab, links, every button and stepper.
    static let app = Color("app")
    static let appSoft = Color("appSoft")
    static let onApp = Color("onApp")
    static let bad = Color("bad")
    static let badSoft = Color("badSoft")
    static let ok = Color("ok")
    static let okSoft = Color("okSoft")
    static let demo = Color("demo")

    static func section(_ s: StockSection) -> Color {
        s == .foh ? Color("sectionFOH") : Color("sectionBOH")
    }

    static func sectionSoft(_ s: StockSection) -> Color {
        s == .foh ? Color("sectionFOHSoft") : Color("sectionBOHSoft")
    }

    // Spacing and shape
    static let margin: CGFloat = 16
    static let cardRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 12
}

extension View {
    /// White (or dark) rounded card, as used for lists of rows.
    func card(radius: CGFloat = Theme.cardRadius) -> some View {
        background(Theme.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Standard screen side margins.
    func screenPadding() -> some View {
        padding(.horizontal, Theme.margin)
    }
}
