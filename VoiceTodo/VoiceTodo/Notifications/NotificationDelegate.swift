import Foundation
import UserNotifications
import CoreData

class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    let persistenceController: PersistenceController
    var onOpenTask: ((UUID) -> Void)?

    init(persistenceController: PersistenceController = .shared) {
        self.persistenceController = persistenceController
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    // Called when notification is tapped or action is selected
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        guard let taskIdString = userInfo["taskId"] as? String,
              let taskId = UUID(uuidString: taskIdString) else {
            completionHandler()
            return
        }

        let context = persistenceController.container.viewContext

        switch response.actionIdentifier {
        case "MARK_DONE":
            markTaskDone(taskId: taskId, context: context)

        case "SNOOZE_15":
            snoozeTask(taskId: taskId, minutes: 15, context: context)

        case "OPEN_TASK", UNNotificationDefaultActionIdentifier:
            onOpenTask?(taskId)

        default:
            break
        }

        completionHandler()
    }

    // Called when notification arrives while app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show banner even when app is open
        completionHandler([.banner, .sound, .list])
    }

    // MARK: - Actions

    private func markTaskDone(taskId: UUID, context: NSManagedObjectContext) {
        guard let task = fetchTask(id: taskId, context: context) else { return }
        task.status = "done"
        task.completedAt = Date()
        task.updatedAt = Date()

        // Log event
        let event = TaskEventEntity(context: context)
        event.id = UUID()
        event.eventType = "status_changed"
        event.oldValue = task.status
        event.newValue = "done"
        event.timestamp = Date()
        event.task = task

        // Cancel further notifications
        let notifId = "task-\(taskId.uuidString)-remind"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notifId, "\(notifId)-overdue"])

        // Handle recurrence
        if let rule = task.recurrenceRule, let dueAt = task.dueAt {
            createNextRecurrence(task: task, rule: rule, currentDue: dueAt, context: context)
        }

        try? context.save()
    }

    private func snoozeTask(taskId: UUID, minutes: Int, context: NSManagedObjectContext) {
        guard let task = fetchTask(id: taskId, context: context) else { return }
        let snoozeUntil = Date().addingTimeInterval(Double(minutes) * 60)

        // Schedule new notification
        let content = UNMutableNotificationContent()
        content.title = "Snoozed Reminder"
        content.body = task.wrappedTitle
        content.sound = .default
        content.categoryIdentifier = "TASK_REMINDER"
        content.userInfo = ["taskId": taskId.uuidString]

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: snoozeUntil)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let identifier = "task-\(taskId.uuidString)-remind"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)

        // Track
        let schedule = NotificationScheduleEntity(context: context)
        schedule.id = UUID()
        schedule.notificationIdentifier = identifier
        schedule.scheduledAt = snoozeUntil
        schedule.snoozedUntil = snoozeUntil
        schedule.snoozeCount = (task.notificationsArray.last?.snoozeCount ?? 0) + 1
        schedule.statusValue = "snoozed"
        schedule.task = task

        try? context.save()
    }

    private func createNextRecurrence(task: TaskItemEntity, rule: String, currentDue: Date, context: NSManagedObjectContext) {
        let cal = Calendar.current
        var nextDue: Date

        switch rule {
        case "daily": nextDue = cal.date(byAdding: .day, value: 1, to: currentDue)!
        case "weekly": nextDue = cal.date(byAdding: .weekOfYear, value: 1, to: currentDue)!
        case "monthly": nextDue = cal.date(byAdding: .month, value: 1, to: currentDue)!
        default: nextDue = cal.date(byAdding: .day, value: 1, to: currentDue)!
        }

        let newTask = TaskItemEntity(context: context)
        newTask.id = UUID()
        newTask.title = task.title
        newTask.notes = task.notes
        newTask.priority = task.priority
        newTask.status = "backlog"
        newTask.list = task.list
        newTask.recurrenceRule = rule
        newTask.tags = task.tags
        newTask.dueAt = nextDue
        newTask.remindAt = nextDue.addingTimeInterval(-1800)
        newTask.createdAt = Date()
        newTask.updatedAt = Date()
        newTask.isDeleted = false

        // Schedule notification for next occurrence
        let notifManager = NotificationManager()
        notifManager.configure()
        notifManager.scheduleReminder(for: newTask, at: newTask.remindAt ?? nextDue)
    }

    private func fetchTask(id: UUID, context: NSManagedObjectContext) -> TaskItemEntity? {
        let request: NSFetchRequest<TaskItemEntity> = NSFetchRequest(entityName: "TaskItemEntity")
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        return try? context.fetch(request).first
    }
}
