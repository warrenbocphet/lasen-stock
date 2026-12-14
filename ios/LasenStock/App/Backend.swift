import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import FirebaseFunctions
import FirebaseAppCheck

/// Connects the app to Firebase.
/// Debug builds (USE_EMULATOR) talk to the local emulator started with
/// `cd firebase && firebase emulators:start`, using the fake project "demo-lasen".
/// Release builds use the real project (lasen-superapp) from GoogleService-Info.plist, with App Check.
enum Backend {
    static func configure() {
        #if USE_EMULATOR
        let options = FirebaseOptions(googleAppID: "1:123456789012:ios:0123456789abcdef", gcmSenderID: "123456789012")
        options.projectID = "demo-lasen"
        options.apiKey = "AIzaSyEmulatorOnlyNotARealKey0000000000"
        options.storageBucket = "demo-lasen.appspot.com"
        options.bundleID = Bundle.main.bundleIdentifier ?? "au.lasen.stock"
        // The emulator has no App Check; without this, Firebase would try Apple's DeviceCheck by default.
        AppCheck.setAppCheckProviderFactory(NoAppCheckFactory())
        FirebaseApp.configure(options: options)

        // The simulator reaches the Mac at 127.0.0.1. Override with EMULATOR_HOST for a device on the same Wi-Fi.
        let host = ProcessInfo.processInfo.environment["EMULATOR_HOST"] ?? "127.0.0.1"
        Auth.auth().useEmulator(withHost: host, port: 9099)
        let settings = FirestoreSettings()
        settings.host = "\(host):8080"
        settings.isSSLEnabled = false
        settings.cacheSettings = PersistentCacheSettings(sizeBytes: NSNumber(value: FirestoreCacheSizeUnlimited))
        Firestore.firestore().settings = settings
        Storage.storage().useEmulator(withHost: host, port: 9199)
        functions.useEmulator(withHost: host, port: 5001)
        #else
        // Must be set before configure(): every Firebase request then carries an App Check token.
        AppCheck.setAppCheckProviderFactory(AppAttestFactory())
        FirebaseApp.configure()
        let settings = FirestoreSettings()
        // Every tap is saved on the phone first and synced later (spec §7).
        settings.cacheSettings = PersistentCacheSettings(sizeBytes: NSNumber(value: FirestoreCacheSizeUnlimited))
        Firestore.firestore().settings = settings
        #endif
    }

    static var db: Firestore { Firestore.firestore() }

    /// Cloud Functions live in Sydney (australia-southeast1), next to the database.
    static var functions: Functions { Functions.functions(region: "australia-southeast1") }

    /// Calls a server function (Square connection and sync). Owner-only functions check the role on the server.
    static func call(_ name: String, _ data: [String: Any] = [:]) async throws -> [String: Any] {
        let result = try await functions.httpsCallable(name).call(data)
        return result.data as? [String: Any] ?? [:]
    }
}

enum AppInfo {
    /// Placeholder until the owner gives the real privacy policy page.
    static let privacyPolicyURL = URL(string: "https://lasen.au/privacy")!

    static var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

/// Apple App Attest for App Check (Release builds only; the simulator and emulator don't use it).
final class AppAttestFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        AppAttestProvider(app: app)
    }
}

/// Emulator builds: no App Check provider at all.
final class NoAppCheckFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? { nil }
}
