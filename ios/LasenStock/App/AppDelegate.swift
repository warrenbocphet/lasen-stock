import UIKit
import UserNotifications
import FirebaseMessaging
import FirebaseFirestore
import FirebaseAuth

extension Notification.Name {
    /// userInfo["tab"]: an AppTab raw value to open (from a tapped notification).
    static let openTab = Notification.Name("au.lasen.stock.openTab")
}

/// Push notifications: shows them while the app is open, routes taps to the right tab (spec §9),
/// and registers this phone's FCM token on the signed-in person's member record.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        #if !USE_EMULATOR
        Messaging.messaging().delegate = self
        application.registerForRemoteNotifications()
        #endif
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        Task { @MainActor in PushTokens.save(fcmToken) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let tab = response.notification.request.content.userInfo["tab"] as? String
        await MainActor.run {
            NotificationCenter.default.post(name: .openTab, object: nil, userInfo: ["tab": tab ?? "count"])
        }
    }
}

/// Keeps the FCM token on the member record so the server can notify this phone.
@MainActor
enum PushTokens {
    private static var pending: String?

    static func save(_ token: String) {
        pending = token
        flush()
    }

    /// Call after sign-in.
    static func flush() {
        guard let token = pending, let uid = Auth.auth().currentUser?.uid else { return }
        Task {
            guard let rid = try? await Backend.db.collection("userIndex").document(uid).getDocument().data()?["restaurantId"] as? String else { return }
            try? await Backend.db.collection("restaurants").document(rid).collection("members").document(uid)
                .updateData(["fcmTokens": FieldValue.arrayUnion([token])])
        }
    }
}
