import Foundation
import UserNotifications

class NotificationManager: ObservableObject {
    @Published var isAuthorized = false

    private let center = UNUserNotificationCenter.current()
    private let maxSnoozeCount: Int16 = 5

    // MARK: - Setup

    func configure() {
        registerCategories()
        checkAuthorization()
    }

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.isAuthorized = granted
            }
            if let error = error {
                print("Notification auth error: \(error)")
            }
        }
    }

    private func checkAuthorization() {
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }

    private func registerCategories() {
        let doneAction = UNNotificationAction(
            identifier: "MARK_DONE",
            title: "Mark Done",
            options: [.destructive]
        )
        let snooze15Action = UNNotificationAction(
            identifier: "SNOOZE_15",
            title: "Snooze 15 min",
            options: []
        )
        let openAction = UNNotificationAction(
            identifier: "OPEN_TASK",
            title: "Open",
            options: [.foreground]
        )

        let category = UNNotificationCategory(
            identifier: "TASK_REMINDER",
            actions: [doneAction, snooze15Action, openAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )

        center.setNotificationCategories([category])
    }

    // MARK: - Schedule

    func scheduleReminder(for task: TaskItemEntity, at date: Date) {
        guard isAuthorized else {
            requestPermission()
            return
        }

        guard date > Date() else {
            // If remind time is in the past, schedule 1 minute from now
            scheduleReminder(for: task, at: Date().addingTimeInterval(60))
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Reminder"
        content.body = task.wrappedTitle
        content.sound = .default
        content.categoryIdentifier = "TASK_REMINDER"
        content.userInfo = [
            "taskId": task.id?.uuidString ?? "",
            "taskTitle": task.wrappedTitle
        ]

        // Urgent tasks break through Focus
        if task.wrappedPriority == .urgent {
            content.interruptionLevel = .timeSensitive
        } else {
            content.interruptionLevel = .active
        }

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: date
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)

        let identifier = notificationId(for: task)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.add(request) { error in
            if let error = error {
                print("Failed to schedule notification: \(error)")
            }
        }

        // Track in Core Data
        if let context = task.managedObjectContext {
            let schedule = NotificationScheduleEntity(context: context)
            schedule.id = UUID()
            schedule.notificationIdentifier = identifier
            schedule.scheduledAt = date
            schedule.statusValue = "pending"
            schedule.isOverdueEscalation = false
            schedule.task = task
            try? context.save()
        }
    }

    // MARK: - Cancel

    func cancelReminders(for task: TaskItemEntity) {
        let identifier = notificationId(for: task)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        // Also cancel overdue escalation
        let overdueId = "\(identifier)-overdue"
        center.removePendingNotificationRequests(withIdentifiers: [overdueId])

        // Update Core Data records
        for notif in task.notificationsArray where notif.wrappedStatus != .canceled {
            notif.statusValue = "canceled"
        }
        try? task.managedObjectContext?.save()
    }

    // MARK: - Snooze

    func snooze(task: TaskItemEntity, until date: Date) {
        // Check snooze cap
        let currentNotif = task.notificationsArray.first { $0.wrappedStatus != .canceled }
        if let notif = currentNotif, notif.snoozeCount >= maxSnoozeCount {
            // At cap — schedule with a warning message
            scheduleSnoozeCapWarning(for: task)
            return
        }

        // Cancel current
        cancelReminders(for: task)

        // Reschedule
        let content = UNMutableNotificationContent()
        content.title = "Snoozed Reminder"
        content.body = task.wrappedTitle
        content.sound = .default
        content.categoryIdentifier = "TASK_REMINDER"
        content.userInfo = [
            "taskId": task.id?.uuidString ?? "",
            "taskTitle": task.wrappedTitle
        ]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: date
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let identifier = notificationId(for: task)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.add(request)

        // Track
        if let context = task.managedObjectContext {
            let schedule = NotificationScheduleEntity(context: context)
            schedule.id = UUID()
            schedule.notificationIdentifier = identifier
            schedule.scheduledAt = date
            schedule.snoozedUntil = date
            schedule.snoozeCount = (currentNotif?.snoozeCount ?? 0) + 1
            schedule.statusValue = "snoozed"
            schedule.task = task
            try? context.save()
        }
    }

    private func scheduleSnoozeCapWarning(for task: TaskItemEntity) {
        let content = UNMutableNotificationContent()
        content.title = "Reminder (snoozed 5 times)"
        content.body = "\(task.wrappedTitle) — consider completing or rescheduling this task"
        content.sound = .default
        content.categoryIdentifier = "TASK_REMINDER"
        content.userInfo = ["taskId": task.id?.uuidString ?? ""]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 60, repeats: false)
        let request = UNNotificationRequest(identifier: notificationId(for: task),
                                            content: content, trigger: trigger)
        center.add(request)
    }

    // MARK: - Overdue Escalation

    func scheduleOverdueEscalation(for task: TaskItemEntity) {
        let identifier = "\(notificationId(for: task))-overdue"

        let content = UNMutableNotificationContent()
        content.title = "Overdue"
        content.body = "\(task.wrappedTitle) — was due \(task.dueAt?.relativeDescription ?? "earlier")"
        content.sound = .default
        content.categoryIdentifier = "TASK_REMINDER"
        content.userInfo = [
            "taskId": task.id?.uuidString ?? "",
            "isOverdue": true
        ]

        // Fire daily at 9:00 AM
        var dateComponents = DateComponents()
        dateComponents.hour = 9
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.add(request)
    }

    func cancelOverdueEscalation(for task: TaskItemEntity) {
        let identifier = "\(notificationId(for: task))-overdue"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    // MARK: - Helpers

    private func notificationId(for task: TaskItemEntity) -> String {
        "task-\(task.id?.uuidString ?? UUID().uuidString)-remind"
    }

    // MARK: - Pending count (for iOS 64-limit awareness)

    func getPendingCount(completion: @escaping (Int) -> Void) {
        center.getPendingNotificationRequests { requests in
            DispatchQueue.main.async {
                completion(requests.count)
            }
        }
    }
}
