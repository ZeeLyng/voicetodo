import CoreData
import CloudKit

struct PersistenceController {
    static let shared = PersistenceController()

    let container: NSPersistentCloudKitContainer

    // MARK: - Preview support
    static var preview: PersistenceController = {
        let controller = PersistenceController(inMemory: true)
        let ctx = controller.container.viewContext

        // Seed sample lists
        let work = TaskListEntity(context: ctx)
        work.id = UUID()
        work.name = "Work"
        work.colorHex = "#007AFF"
        work.iconName = "briefcase.fill"
        work.sortOrder = 0
        work.createdAt = Date()

        let home = TaskListEntity(context: ctx)
        home.id = UUID()
        home.name = "Home"
        home.colorHex = "#34C759"
        home.iconName = "house.fill"
        home.sortOrder = 1
        home.createdAt = Date()

        let personal = TaskListEntity(context: ctx)
        personal.id = UUID()
        personal.name = "Personal"
        personal.colorHex = "#FF9500"
        personal.iconName = "person.fill"
        personal.sortOrder = 2
        personal.createdAt = Date()

        // Seed sample tasks
        let sampleTasks: [(String, String, String, TaskListEntity?, Date?)] = [
            ("Send payroll report", "high", "backlog", work, Calendar.current.date(byAdding: .hour, value: 3, to: Date())),
            ("Buy groceries", "medium", "backlog", home, Calendar.current.date(byAdding: .day, value: 0, to: Calendar.current.startOfDay(for: Date()).addingTimeInterval(17 * 3600))),
            ("Call dentist", "high", "in_progress", personal, Calendar.current.date(byAdding: .day, value: 1, to: Date())),
            ("Review PR #42", "urgent", "backlog", work, Date().addingTimeInterval(-3600)), // overdue
            ("Fix kitchen faucet", "low", "blocked", home, Calendar.current.date(byAdding: .day, value: 3, to: Date())),
            ("Plan weekend trip", "medium", "backlog", personal, nil),
            ("Update resume", "medium", "backlog", nil, nil), // inbox
        ]

        for (title, priority, status, list, due) in sampleTasks {
            let task = TaskItemEntity(context: ctx)
            task.id = UUID()
            task.title = title
            task.priority = priority
            task.status = status
            task.list = list
            task.dueAt = due
            if let due = due {
                task.remindAt = due.addingTimeInterval(-30 * 60)
            }
            task.createdAt = Date()
            task.updatedAt = Date()
            task.isDeleted = false
        }

        try? ctx.save()
        return controller
    }()

    init(inMemory: Bool = false) {
        container = NSPersistentCloudKitContainer(name: "VoiceTodo")

        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }

        // CloudKit configuration
        guard let description = container.persistentStoreDescriptions.first else {
            fatalError("No persistent store description found")
        }
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)

        container.loadPersistentStores { _, error in
            if let error = error as NSError? {
                // In production, handle gracefully — log + alert user
                fatalError("Core Data load error: \(error), \(error.userInfo)")
            }
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
}
