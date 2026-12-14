import Foundation
import Observation
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import LasenCore

/// A short message shown on the Sign in screen.
struct Notice: Equatable {
    enum Tone { case bad, good, neutral }
    var text: String
    var tone: Tone

    static let wrongPassword = Notice(text: "Email or password is wrong. Try again, or tap Forgot password.", tone: .bad)
    static let noConnection = Notice(text: "No internet. Sign in needs a connection the first time. Try again when you have Wi-Fi.", tone: .neutral)
    static let disabled = Notice(text: "This account can’t open the app any more. Ask the owner if this is a mistake.", tone: .bad)
    static let tooManyTries = Notice(text: "Too many tries. Wait a minute and try again.", tone: .bad)
    static let noRestaurant = Notice(text: "This account isn’t linked to a restaurant yet. Ask the owner to add you.", tone: .bad)
    static let needEmail = Notice(text: "Type your email first, then tap Forgot password.", tone: .neutral)
    static func resetSent(_ email: String) -> Notice { Notice(text: "We sent a reset link to \(email).", tone: .good) }
    static let invalidEmail = Notice(text: "That email doesn’t look right. Check it and tap Forgot password again.", tone: .bad)
    static let sendFailed = Notice(text: "Couldn’t send the email. Check the internet and try again.", tone: .neutral)
}

/// Who is signed in, which restaurant they belong to, and what they may do.
@MainActor
@Observable
final class SessionStore {
    enum Phase: Equatable {
        case starting
        case signedOut
        case loading
        case failed(String)
        case ready
    }

    private(set) var phase: Phase = .starting
    var notice: Notice?

    private(set) var uid: String?
    private(set) var restaurantId: String?
    private(set) var member: Member?
    private(set) var restaurant: Restaurant?
    /// Fixed for the whole session, so the tabs never change while the app is open (spec §10).
    private(set) var permissions = Permissions(role: .staff)
    /// Live data for the signed-in restaurant.
    private(set) var store: RestaurantStore?
    /// Saves changes for the signed-in person.
    private(set) var writer: StockWriter?

    /// Code from an invite / reset link, waiting for "Set your password".
    var pendingPasswordCode: String?

    @ObservationIgnored private var authHandle: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var permissionsFixed = false
    @ObservationIgnored let sync: SyncMonitor

    init(sync: SyncMonitor) {
        self.sync = sync
    }

    /// This phone is a shared kitchen device (PIN unlock).
    private(set) var sharedDevice: SharedDevice? = SharedDevice.current
    /// The person who unlocked the shared device.
    private(set) var unlockedAt: Date?

    func start() {
        guard authHandle == nil else { return }
        // A shared device always starts locked.
        if sharedDevice != nil { try? Auth.auth().signOut() }
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let uid = user?.uid
            Task { @MainActor in self?.userChanged(uid) }
        }
        #if DEBUG
        // Test hook: launch with LASEN_TEST_EMAIL / LASEN_TEST_PASSWORD to sign in automatically
        // (used for simulator screenshots). Not compiled into release builds.
        let env = ProcessInfo.processInfo.environment
        if let email = env["LASEN_TEST_EMAIL"], let password = env["LASEN_TEST_PASSWORD"] {
            Task {
                if Auth.auth().currentUser?.email != email { try? Auth.auth().signOut() }
                await signIn(email: email, password: password)
            }
        }
        #endif
    }

    // MARK: - Session lifecycle

    private func userChanged(_ newUid: String?) {
        guard newUid != uid || phase == .starting else { return }
        stopListening()
        uid = newUid
        guard let newUid else {
            phase = .signedOut
            return
        }
        phase = .loading
        Task { await loadMembership(uid: newUid) }
    }

    func retryLoading() {
        guard let uid else { return }
        phase = .loading
        Task { await loadMembership(uid: uid) }
    }

    private func loadMembership(uid: String) async {
        do {
            let snap = try await Backend.db.collection("userIndex").document(uid).getDocument()
            guard let rid = snap.data()?["restaurantId"] as? String else {
                notice = .noRestaurant
                signOut()
                return
            }
            restaurantId = rid
            listenToMember(rid: rid, uid: uid)
            listenToRestaurant(rid: rid)
        } catch {
            phase = .failed("Couldn’t load your restaurant. Check your connection and try again.")
        }
    }

    private func listenToMember(rid: String, uid: String) {
        let ref = Backend.db.collection("restaurants").document(rid).collection("members").document(uid)
        listeners.append(ref.addSnapshotListener { [weak self] snap, error in
            let member = try? snap?.data(as: Member.self)
            let failed = error != nil
            Task { @MainActor in self?.memberChanged(member, failed: failed, ref: ref) }
        })
    }

    private func memberChanged(_ m: Member?, failed: Bool, ref: DocumentReference) {
        // A permission error here means access was removed.
        guard let m, !failed else {
            if phase == .loading || phase == .ready {
                notice = .disabled
                signOut()
            }
            return
        }
        switch m.status {
        case .removed:
            notice = .disabled
            signOut()
        case .invited:
            // First sign-in after an invite: accept it.
            ref.updateData(["status": MemberStatus.active.rawValue, "activatedAt": FieldValue.serverTimestamp()])
        case .active:
            member = m
            if !permissionsFixed {
                permissions = Permissions(role: m.role, isSharedDevice: sharedDevice != nil)
                permissionsFixed = true
            }
            becomeReadyIfLoaded()
        }
    }

    private func listenToRestaurant(rid: String) {
        let ref = Backend.db.collection("restaurants").document(rid)
        listeners.append(ref.addSnapshotListener { [weak self] snap, _ in
            let r = try? snap?.data(as: Restaurant.self)
            Task { @MainActor in
                guard let self, let r else { return }
                self.restaurant = r
                self.becomeReadyIfLoaded()
            }
        })
    }

    private func becomeReadyIfLoaded() {
        guard phase != .ready, member != nil, restaurant != nil, let rid = restaurantId else { return }
        let store = RestaurantStore(restaurantId: rid)
        store.start()
        self.store = store
        if let uid { writer = StockWriter(restaurantId: rid, uid: uid, sync: sync) }
        sync.reconcileAfterLaunch()
        PushTokens.flush()
        phase = .ready
    }

    private func stopListening() {
        listeners.forEach { $0.remove() }
        listeners = []
        store?.stop()
        store = nil
        writer = nil
        member = nil
        restaurant = nil
        restaurantId = nil
        permissionsFixed = false
        permissions = Permissions(role: .staff)
    }

    // MARK: - Actions

    func signIn(email: String, password: String) async {
        notice = nil
        do {
            try await Auth.auth().signIn(withEmail: email.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            notice = Self.notice(for: error)
        }
    }

    /// "Forgot password?": the server emails a reset link from the restaurant's Gmail.
    /// It answers the same whether or not the email has an account.
    func sendPasswordReset(email: String) async {
        let email = email.trimmingCharacters(in: .whitespaces)
        guard !email.isEmpty else { notice = .needEmail; return }
        do {
            _ = try await Backend.call("requestPasswordEmail", ["email": email])
            notice = .resetSent(email)
        } catch {
            notice = Self.resetNotice(for: error)
        }
    }

    nonisolated static func resetNotice(for error: Error) -> Notice {
        let ns = error as NSError
        return ns.domain == FunctionsErrorDomain && ns.code == FunctionsErrorCode.invalidArgument.rawValue ? .invalidEmail : .sendFailed
    }

    func signOut() {
        try? Auth.auth().signOut()
        sync.resetForSignOut()
        unlockedAt = nil
    }

    // MARK: - Shared device

    /// Unlock with a PIN: the server checks the device and the PIN, and returns a sign-in for that person.
    func unlock(pin: String) async -> String? {
        guard let d = sharedDevice else { return "Shared mode is off." }
        do {
            let res = try await Backend.call("unlockWithPin", ["restaurantId": d.restaurantId, "deviceId": d.deviceId,
                                                               "deviceSecret": d.deviceSecret, "pin": pin])
            guard let token = res["token"] as? String else { return "PIN not found. Try again." }
            try await Auth.auth().signIn(withCustomToken: token)
            unlockedAt = Date()
            return nil
        } catch {
            let ns = error as NSError
            if ns.code == AuthCodes.networkError || ns.domain == NSURLErrorDomain { return "No internet. Unlocking needs a connection." }
            return (ns.userInfo["NSLocalizedDescription"] as? String) ?? "PIN not found. Try again."
        }
    }

    /// Owner turns this phone into a shared device; it locks straight away.
    func enableSharedDevice() async throws {
        let res = try await Backend.call("enableSharedDevice", ["name": SharedDevice.defaultName])
        guard let rid = res["restaurantId"] as? String, let id = res["deviceId"] as? String, let secret = res["deviceSecret"] as? String else { return }
        let d = SharedDevice(restaurantId: rid, deviceId: id, deviceSecret: secret, name: SharedDevice.defaultName)
        SharedDevice.save(d)
        sharedDevice = d
        signOut()
    }

    /// From the PIN screen: an Owner signs in with email and password to turn shared mode off.
    func disableSharedDevice(email: String, password: String) async -> String? {
        do {
            try await Auth.auth().signIn(withEmail: email.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            return Self.notice(for: error).text
        }
        do {
            _ = try await Backend.call("disableSharedDevice", ["deviceId": sharedDevice?.deviceId ?? ""])
        } catch {
            try? Auth.auth().signOut()
            return "Only an Owner can turn shared mode off."
        }
        SharedDevice.clear()
        sharedDevice = nil
        permissionsFixed = false
        // Stay signed in as the Owner on their now-personal device: reload with full permissions.
        let current = uid
        stopListening()
        uid = nil
        userChanged(current)
        return nil
    }

    // MARK: - Account

    /// Notification switches in Settings (the rules let people change only their own).
    func setNotification(_ key: String, _ on: Bool) {
        guard let rid = restaurantId, let uid else { return }
        Backend.db.collection("restaurants").document(rid).collection("members").document(uid)
            .setData(["notificationPrefs": [key: on]], merge: true)
    }

    /// Apple 5.1.1(v). Asks for the password again, then the server deletes the sign-in.
    func deleteAccount(password: String) async throws -> Date {
        guard let user = Auth.auth().currentUser, let email = user.email else { throw NSError(domain: "lasen", code: 1) }
        try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
        _ = try await Backend.call("deleteMyAccount")
        let when = Date()
        signOut()
        notice = Notice(text: "Account deleted on \(TradingDayCalendar().tradingDate(at: when).short) at \(TimeOfDayText.time(when)).", tone: .good)
        return when
    }

    /// Change password from Settings. Asks for the current one again (Firebase needs a recent sign-in).
    func changePassword(current: String, new: String) async throws {
        guard let user = Auth.auth().currentUser, let email = user.email else { return }
        let credential = EmailAuthProvider.credential(withEmail: email, password: current)
        try await user.reauthenticate(with: credential)
        try await user.updatePassword(to: new)
    }

    /// "Set your password" from an invite link, then sign straight in.
    func completeInvite(code: String, password: String) async throws {
        let email = try await Auth.auth().verifyPasswordResetCode(code)
        try await Auth.auth().confirmPasswordReset(withCode: code, newPassword: password)
        try await Auth.auth().signIn(withEmail: email, password: password)
        pendingPasswordCode = nil
    }

    /// The first-scan notice that invoices go to an outside AI (Apple 5.1.2(i)).
    var hasAcceptedAINotice: Bool { member?.aiNoticeAcceptedAt != nil }

    func acceptAINotice() {
        guard let rid = restaurantId, let uid else { return }
        Backend.db.collection("restaurants").document(rid).collection("members").document(uid)
            .updateData(["aiNoticeAcceptedAt": FieldValue.serverTimestamp()])
    }

    func emailForCode(_ code: String) async -> String? {
        try? await Auth.auth().verifyPasswordResetCode(code)
    }

    /// Handles lasenstock://set-password?oobCode=… and Firebase's password email link
    /// (https://lasen-superapp.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=…, opened as a universal link).
    /// Other Firebase actions (verify or recover email) are ignored.
    func handle(url: URL) {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let code = items.first(where: { $0.name == "oobCode" })?.value else { return }
        if let mode = items.first(where: { $0.name == "mode" })?.value, mode != "resetPassword" { return }
        pendingPasswordCode = code
    }

    // MARK: - Errors

    /// Firebase Auth error codes (FIRAuthErrorCode). Kept as numbers so they don't depend on SDK type changes.
    enum AuthCodes {
        static let invalidCredential = 17004
        static let userDisabled = 17005
        static let invalidEmail = 17008
        static let wrongPassword = 17009
        static let tooManyRequests = 17010
        static let userNotFound = 17011
        static let requiresRecentLogin = 17014
        static let networkError = 17020
        static let weakPassword = 17026
        static let expiredActionCode = 17029
        static let invalidActionCode = 17030
    }

    nonisolated static func notice(for error: Error) -> Notice {
        switch (error as NSError).code {
        case AuthCodes.networkError: .noConnection
        case AuthCodes.userDisabled: .disabled
        case AuthCodes.tooManyRequests: .tooManyTries
        default: .wrongPassword
        }
    }

    nonisolated static func message(for error: Error) -> String {
        switch (error as NSError).code {
        case AuthCodes.networkError: "No internet. Try again when you have Wi-Fi."
        case AuthCodes.wrongPassword, AuthCodes.invalidCredential: "Your current password is wrong."
        case AuthCodes.weakPassword: "Choose a longer password."
        case AuthCodes.expiredActionCode, AuthCodes.invalidActionCode: "This link has expired or was already used. Ask the owner to send a new invite."
        case AuthCodes.tooManyRequests: "Too many tries. Wait a minute and try again."
        default: "Something went wrong. Try again."
        }
    }
}
