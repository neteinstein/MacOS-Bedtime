import AppKit
import UserNotifications

/// Wind-down's reminders as macOS notifications, with Snooze and Skip tonight on them. Asks for
/// permission the first time one is posted, or when a rule picks notifications in Settings.
@MainActor
enum Notifier {
    enum Action {
        case snooze(minutes: Int)
        case skipTonight
    }

    /// Off in the demo, which must show nothing of its own.
    static var isEnabled = true
    /// What to do when a notification's button is clicked; set by the controller.
    static var onAction: ((Action) -> Void)?

    static let reminderCategory = "winddown.reminder"
    static let snoozeAction = "winddown.snooze"
    static let skipAction = "winddown.skip"

    private static var center: UNUserNotificationCenter? {
        // UNUserNotificationCenter needs a bundle; a bare `swift run` binary has none and crashes.
        guard isEnabled, Bundle.main.bundleIdentifier != nil else { return nil }
        let center = UNUserNotificationCenter.current()
        if center.delegate == nil {
            center.delegate = NotificationHandler.shared
            center.setNotificationCategories([
                UNNotificationCategory(identifier: reminderCategory, actions: [
                    UNNotificationAction(identifier: snoozeAction, title: "Snooze 15 min", options: []),
                    UNNotificationAction(identifier: skipAction, title: "Skip tonight", options: []),
                ], intentIdentifiers: [], options: []),
            ])
        }
        return center
    }

    /// Asks for permission now, if it hasn't been asked yet.
    static func requestPermission() {
        guard let center else { return }
        Task {
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
        }
    }

    /// Posts a reminder now. `id` replaces an earlier one with the same id still on screen.
    static func post(id: String, title: String, body: String, withActions: Bool) {
        guard let center else { return }
        Task {
            let granted: Bool
            switch await center.notificationSettings().authorizationStatus {
            case .authorized, .provisional: granted = true
            case .notDetermined: granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            default: granted = false
            }
            guard granted else {
                AppLog.write("Notifications aren't allowed, so \"\(title)\" wasn't shown")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            if withActions { content.categoryIdentifier = reminderCategory }
            do {
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
            } catch {
                AppLog.write("Couldn't post a notification: \(error)")
            }
        }
    }

    fileprivate static func handle(_ actionIdentifier: String) {
        switch actionIdentifier {
        case snoozeAction: onAction?(.snooze(minutes: 15))
        case skipAction: onAction?(.skipTonight)
        default: break
        }
    }
}

/// Handles the notification buttons, and shows notifications while Wind-down is the active app
/// (its menu open), which macOS otherwise holds back.
private final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        DispatchQueue.main.async { MainActor.assumeIsolated { Notifier.handle(action) } }
        completionHandler()
    }
}
