import Foundation
import Network
import Observation
import FirebaseFirestore
import LasenCore

/// Drives the calm sync line at the top-left of main screens (spec §7).
///
/// Firestore saves every write on the phone at once and sends it when online.
/// We count writes the server has not confirmed yet. The count is kept on disk so it
/// survives a restart; on launch `waitForPendingWrites` clears it once everything is sent.
@MainActor
@Observable
final class SyncMonitor {
    private(set) var isOnline = true
    private(set) var pending = 0
    /// A rare save error, shown as a small line with Retry. Never a pop-up.
    private(set) var saveError: String?

    @ObservationIgnored private var retryAction: (() -> Void)?
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private static let pendingKey = "sync.pendingWrites"
    @ObservationIgnored private let defaults: UserDefaults

    /// `defaults` is where the waiting count is kept between launches (tests pass their own).
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pending = defaults.integer(forKey: Self.pendingKey)
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "au.lasen.stock.network"))
    }

    /// Call once Firebase is configured and someone is signed in.
    func reconcileAfterLaunch() {
        guard pending > 0 else { return }
        Firestore.firestore().waitForPendingWrites { [weak self] _ in
            Task { @MainActor in self?.setPending(0) }
        }
    }

    var text: String { SyncStatusText.text(online: isOnline, pending: pending) }

    /// Runs a Firestore write and tracks it until the server confirms.
    /// `operation` must call its completion exactly once (Firestore's write completions do).
    /// The UI never waits: Firestore applies the change locally straight away.
    func write(_ what: String, _ operation: @escaping (@escaping (Error?) -> Void) -> Void) {
        setPending(pending + 1)
        operation { [weak self] error in
            Task { @MainActor in
                guard let self else { return }
                self.setPending(max(0, self.pending - 1))
                if error != nil {
                    self.saveError = "Couldn't save \(what)"
                    self.retryAction = { [weak self] in self?.write(what, operation) }
                }
            }
        }
    }

    func retry() {
        let action = retryAction
        saveError = nil
        retryAction = nil
        action?()
    }

    func dismissError() {
        saveError = nil
        retryAction = nil
    }

    func resetForSignOut() {
        setPending(0)
        dismissError()
    }

    private func setPending(_ n: Int) {
        pending = n
        defaults.set(n, forKey: Self.pendingKey)
    }
}
