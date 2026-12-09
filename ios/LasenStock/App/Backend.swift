import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

/// Connects the app to Firebase.
/// Debug builds (USE_EMULATOR) talk to the local emulator started with
/// `cd firebase && firebase emulators:start`, using the fake project "demo-lasen".
/// Release builds use the real project from GoogleService-Info.plist (added later).
enum Backend {
    static func configure() {
        #if USE_EMULATOR
        let options = FirebaseOptions(googleAppID: "1:123456789012:ios:0123456789abcdef", gcmSenderID: "123456789012")
        options.projectID = "demo-lasen"
        options.apiKey = "AIzaSyEmulatorOnlyNotARealKey000000000"
        options.storageBucket = "demo-lasen.appspot.com"
        options.bundleID = Bundle.main.bundleIdentifier ?? "au.lasen.stock"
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
        #else
        FirebaseApp.configure()
        let settings = FirestoreSettings()
        // Every tap is saved on the phone first and synced later (spec §7).
        settings.cacheSettings = PersistentCacheSettings(sizeBytes: NSNumber(value: FirestoreCacheSizeUnlimited))
        Firestore.firestore().settings = settings
        #endif
    }

    static var db: Firestore { Firestore.firestore() }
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
