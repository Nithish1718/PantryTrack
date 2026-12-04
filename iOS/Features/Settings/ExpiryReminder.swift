import Foundation
import UserNotifications

@MainActor
enum ExpiryReminder {
    private static let id = "larder.daily-expiry-check"

    static func scheduledTime() async -> Date? {
        let center = UNUserNotificationCenter.current()
        let request = await center.pendingNotificationRequests().first { $0.identifier == id }
        guard let trigger = request?.trigger as? UNCalendarNotificationTrigger,
              let hour = trigger.dateComponents.hour,
              let minute = trigger.dateComponents.minute else { return nil }
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now)
    }

    static func schedule(at time: Date) async throws {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert, .sound]) else {
            throw APIError(status: 0, message: "Allow Larder notifications in iPhone Settings to set a reminder.")
        }

        let content = UNMutableNotificationContent()
        content.title = "Check your pantry"
        content.body = "Open Larder to see what to use before it expires."
        content.sound = .default
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func turnOff() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }
}
