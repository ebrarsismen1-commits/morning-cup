import UIKit
import UserNotifications

/// Sabah hatırlatmasına dokunulmasını yakalar. Bildirim merkezinin temsilcisi uygulama açılışı
/// bitmeden atanmalıdır; yoksa uygulamayı bildirimle açan dokunuş kaybolur.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// `MorningCupApp` model hazır olunca bağlar. Ondan önce gelen dokunuş bekletilir.
    var onReminderOpened: (() -> Void)? {
        didSet {
            guard hasPendingReminder, let onReminderOpened else { return }
            hasPendingReminder = false
            onReminderOpened()
        }
    }

    private var hasPendingReminder = false

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        MetaAds.start(application: application, launchOptions: launchOptions)
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.notification.request.identifier.hasPrefix(MorningReminderPlanner.identifierPrefix) else { return }
        await MainActor.run { reminderOpened() }
    }

    /// Uygulama açıkken gelen hatırlatma gösterilmez; okur zaten uygulamada.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        []
    }

    private func reminderOpened() {
        if let onReminderOpened {
            onReminderOpened()
        } else {
            hasPendingReminder = true
        }
    }
}
