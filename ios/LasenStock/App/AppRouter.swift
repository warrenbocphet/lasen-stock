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

    /// Last FOH/BOH section, remembered per person (spec §10 "Section switch").
    var section: StockSection {
        didSet { defaults.set(section.rawValue, forKey: sectionKey) }
    }

    @ObservationIgnored private let sectionKey: String
    @ObservationIgnored private let defaults: UserDefaults

    init(uid: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sectionKey = "section.\(uid)"
        section = defaults.string(forKey: sectionKey).flatMap(StockSection.init(rawValue:)) ?? .boh
    }
}
