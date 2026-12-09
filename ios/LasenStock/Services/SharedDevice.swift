import Foundation
import Security
import UIKit

/// Shared device mode (spec §10.12): this phone/iPad stays in the kitchen; staff unlock it with a PIN.
/// The device's id and secret are kept in the Keychain (never in plain files).
struct SharedDevice: Codable, Equatable {
    let restaurantId: String
    let deviceId: String
    let deviceSecret: String
    let name: String

    private static let service = "au.lasen.stock.shared-device"

    static var current: SharedDevice? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(SharedDevice.self, from: data)
    }

    static func save(_ device: SharedDevice) {
        clear()
        guard let data = try? JSONEncoder().encode(device) else { return }
        let item: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                   kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                                   kSecValueData as String: data]
        SecItemAdd(item as CFDictionary, nil)
    }

    static func clear() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
    }

    static var defaultName: String { UIDevice.current.userInterfaceIdiom == .pad ? "Kitchen iPad" : "Kitchen phone" }
}

/// Records any touch on the screen (for auto-lock), without getting in the way of taps and scrolls.
final class TouchActivityRecognizer: UIGestureRecognizer {
    var onTouch: () -> Void = {}

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouch()
        state = .failed
    }
}
