import Foundation
@preconcurrency import UserNotifications

final class NotificationBridge: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationBridge()

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == Reminders.logDoseActionID else { return }
        let name = response.notification.request.content.userInfo[Reminders.medicationNameKey] as? String
        await MainActor.run { DoseAction.logFromNotification(medicationName: name) }
    }
}
