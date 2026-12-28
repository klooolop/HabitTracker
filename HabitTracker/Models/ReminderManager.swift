import Foundation
import UserNotifications

enum ReminderManager {
    static let enabledKey = "remindersEnabled"
    static let timeKey = "reminderTime"
    static let requestIdentifier = "dailyHabitReminder"
    private static let habitPrefix = "habitReminder."

    static var defaultTime: Date {
        Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now
    }

    static func reschedule(ifEnabled enabled: Bool, time: Date) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestIdentifier])
        guard enabled else { return }

        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        let content = UNMutableNotificationContent()
        content.title = "Habit check-in"
        content.body = "Don't forget your habits today. Keep your momentum going!"
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(
            UNNotificationRequest(identifier: requestIdentifier, content: content, trigger: trigger)
        )
    }

    static func restoreScheduledReminder() {
        let defaults = AppSettings.sharedDefaults
        let enabled = defaults?.bool(forKey: enabledKey) ?? false
        let rawTime = defaults?.double(forKey: timeKey) ?? 0
        let storedTime = rawTime > 0 ? Date(timeIntervalSince1970: rawTime) : defaultTime
        reschedule(ifEnabled: enabled, time: storedTime)
    }

    static func removeReminder(for habitID: UUID) {
        let center = UNUserNotificationCenter.current()
        let base = "\(habitPrefix)\(habitID.uuidString)"
        let ids = [base] + (1...7).map { "\(base).\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    static func scheduleReminder(for habit: Habit) {
        removeReminder(for: habit.id)
        guard habit.reminderEnabled, !habit.isArchived, !habit.isPaused else { return }

        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = habit.name
        content.body = habit.motivation.isEmpty
            ? "Time for your habit check-in!"
            : habit.motivation
        content.sound = .default

        let base = "\(habitPrefix)\(habit.id.uuidString)"
        if habit.schedule == .daily || habit.schedule == .weeklyTarget {
            var comps = DateComponents()
            comps.hour = habit.reminderHour
            comps.minute = habit.reminderMinute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            center.add(UNNotificationRequest(identifier: base, content: content, trigger: trigger))
        } else {
            for weekday in habit.scheduledWeekdaySet {
                var comps = DateComponents()
                comps.weekday = weekday
                comps.hour = habit.reminderHour
                comps.minute = habit.reminderMinute
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                center.add(UNNotificationRequest(identifier: "\(base).\(weekday)", content: content, trigger: trigger))
            }
        }
    }

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }
}
