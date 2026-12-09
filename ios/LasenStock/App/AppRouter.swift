import SwiftUI
import Observation
import LasenCore

enum AppTab: String, Hashable {
    case count, order, prep, kitchen, cost
}

/// App-wide navigation state for one signed-in person.
@MainActor
@Observable
final class AppRouter {
    var showSettings = false
    /// A PDF shared into the app ("Open in Stock Control"); opens Today's invoices.
    var incomingPDF: Data?

    /// The selected tab, kept between launches (reopening returns to the same place, spec §7).
    var tab: AppTab {
        didSet { defaults.set(tab.rawValue, forKey: "tab.\(uid)") }
    }

    /// Last FOH/BOH section, remembered per person (spec §10 "Section switch").
    var section: StockSection {
        didSet { defaults.set(section.rawValue, forKey: sectionKey) }
    }

    @ObservationIgnored private let sectionKey: String
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let uid: String

    init(uid: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.uid = uid
        tab = defaults.string(forKey: "tab.\(uid)").flatMap(AppTab.init(rawValue:)) ?? .count
        sectionKey = "section.\(uid)"
        section = defaults.string(forKey: sectionKey).flatMap(StockSection.init(rawValue:)) ?? .boh
    }
}
