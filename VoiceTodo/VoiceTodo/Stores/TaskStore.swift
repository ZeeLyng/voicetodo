import CoreData
import Foundation
import Combine

class TaskStore: ObservableObject {
    let context: NSManagedObjectContext

    @Published var todayTasks: [TaskItemEntity] = []
    @Published var overdueTasks: [TaskItemEntity] = []
    @Published var inboxTasks: [TaskItemEntity] = []
    @Published var lists: [TaskListEntity] = []
    @Published var lastEvent: TaskEventEntity?
    @Published var undoAvailable = false

    private var undoTimer: Timer?

    init(context: NSManagedObjectContext) {
        self.context = context
        refresh()
    }

    // MARK: - Refresh all queries
    func refresh() {
        fetchTodayTasks()
        fetchOverdueTasks()
        fetchInboxTasks()
        fetchLists()
    }

    // MARK: - Fetch queries
    func fetchTodayTasks() {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!

        let request: NSFetchRequest<TaskItemEntity> = NSFetchRequest(entityName: "TaskItemEntity")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "isDeleted == NO"),
            NSPredicate(format: "status != %@", "done"),
            NSPredicate(format: "dueAt >= %@ AND dueAt < %@", start as NSDate, end as NSDate)
        ])
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \TaskItemEntity.priority, ascending: true),
            NSSortDescriptor(keyPath: \TaskItemEntity.dueAt, ascending: true)
        ]
        todayTasks = (try? context.fetch(request)) ?? []
    }

    func fetchOverdueTasks() {
        let now = Date()
        let request: NSFetchRequest<TaskItemEntity> = NSFetchRequest(entityName: "TaskItemEntity")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "isDeleted == NO"),
            NSPredicate(format: "status != %@", "done"),
            NSPredicate(format: "dueAt < %@", now as NSDate)
        ])
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \TaskItemEntity.dueAt, ascending: true)
        ]
        overdueTasks = (try? context.fetch(request)) ?? []
    }

    func fetchInboxTasks() {
        let request: NSFetchRequest<TaskItemEntity> = NSFetchRequest(entityName: "TaskItemEntity")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "isDeleted == NO"),
            NSPredicate(format: "list == nil"),
            NSPredicate(format: "status != %@", "done")
        ])
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \TaskItemEntity.createdAt, ascending: false)
        ]
        inboxTasks = (try? context.fetch(request)) ?? []
    }

    func fetchLists() {
        let request: NSFetchRequest<TaskListEntity> = NSFetchRequest(entityName: "TaskListEntity")
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \TaskListEntity.sortOrder, ascending: true)
        ]
        lists = (try? context.fetch(request)) ?? []
    }

    func fetchTasks(matching query: String) -> [TaskItemEntity] {
        let request: NSFetchRequest<TaskItemEntity> = NSFetchRequest(entityName: "TaskItemEntity")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "isDeleted == NO"),
            NSPredicate(format: "title CONTAINS[cd] %@", query)
        ])
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \TaskItemEntity.updatedAt, ascending: false)
        ]
        return (try? context.fetch(request)) ?? []
    }

    func fetchTasksByFilter(_ filter: String, list: String? = nil, priority: String? = nil) -> [TaskItemEntity] {
        let request: NSFetchRequest<TaskItemEntity> = NSFetchRequest(entityName: "TaskItemEntity")
        var predicates: [NSPredicate] = [
            NSPredicate(format: "isDeleted == NO"),
            NSPredicate(format: "status != %@", "done")
        ]

        switch filter {
        case "today":
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
            predicates.append(NSPredicate(format: "dueAt >= %@ AND dueAt < %@", start as NSDate, end as NSDate))
        case "overdue":
            predicates.append(NSPredicate(format: "dueAt < %@", Date() as NSDate))
        case "this_week":
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 7, to: start)!
            predicates.append(NSPredicate(format: "dueAt >= %@ AND dueAt < %@", start as NSDate, end as NSDate))
        default:
            break
        }

        if let listName = list {
            predicates.append(NSPredicate(format: "list.name ==[cd] %@", listName))
        }
        if let pri = priority {
            predicates.append(NSPredicate(format: "priority ==[cd] %@", pri))
        }

        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \TaskItemEntity.dueAt, ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    // MARK: - CRUD

    @discardableResult
    func createTask(
        title: String,
        dueAt: Date? = nil,
        remindAt: Date? = nil,
        priority: String = "medium",
        listName: String? = nil,
        status: String = "backlog",
        recurrence: String? = nil,
        notes: String? = nil,
        tags: String? = nil,
        transcript: String? = nil
    ) -> TaskItemEntity {
        let task = TaskItemEntity(context: context)
        task.id = UUID()
        task.title = title
        task.dueAt = dueAt
        task.remindAt = remindAt
        task.priority = priority
        task.status = status
        task.recurrenceRule = recurrence
        task.notes = notes
        task.tags = tags
        task.createdAt = Date()
        task.updatedAt = Date()
        task.isDeleted = false

        if let listName = listName {
            task.list = findOrCreateList(named: listName)
        }

        logEvent(task: task, type: "created", transcript: transcript)
        save()
        refresh()
        return task
    }

    func updateTask(
        _ task: TaskItemEntity,
        title: String? = nil,
        dueAt: Date?? = nil,
        remindAt: Date?? = nil,
        priority: String? = nil,
        listName: String? = nil,
        status: String? = nil,
        recurrence: String? = nil,
        notes: String? = nil,
        progressPercent: Int? = nil,
        transcript: String? = nil
    ) {
        if let t = title {
            logEvent(task: task, type: "updated", field: "title", old: task.title, new: t, transcript: transcript)
            task.title = t
        }
        if let d = dueAt {
            logEvent(task: task, type: "updated", field: "dueAt",
                     old: task.dueAt?.ISO8601Format(), new: d?.ISO8601Format(), transcript: transcript)
            task.dueAt = d
        }
        if let r = remindAt {
            logEvent(task: task, type: "updated", field: "remindAt",
                     old: task.remindAt?.ISO8601Format(), new: r?.ISO8601Format(), transcript: transcript)
            task.remindAt = r
        }
        if let p = priority {
            logEvent(task: task, type: "updated", field: "priority", old: task.priority, new: p, transcript: transcript)
            task.priority = p
        }
        if let l = listName {
            logEvent(task: task, type: "updated", field: "list", old: task.list?.name, new: l, transcript: transcript)
            task.list = findOrCreateList(named: l)
        }
        if let s = status {
            logEvent(task: task, type: "status_changed", old: task.status, new: s, transcript: transcript)
            task.status = s
            if s == "done" { task.completedAt = Date() }
        }
        if let rec = recurrence {
            task.recurrenceRule = rec
        }
        if let n = notes {
            task.notes = n
        }
        if let pp = progressPercent {
            task.progressPercent = Int16(pp)
        }

        task.updatedAt = Date()
        save()
        refresh()
    }

    func changeStatus(_ task: TaskItemEntity, to newStatus: TaskStatus, transcript: String? = nil) {
        logEvent(task: task, type: "status_changed", old: task.status, new: newStatus.rawValue, transcript: transcript)
        task.status = newStatus.rawValue
        if newStatus == .done {
            task.completedAt = Date()
        }
        task.updatedAt = Date()
        save()
        refresh()
    }

    func softDelete(_ task: TaskItemEntity, transcript: String? = nil) {
        logEvent(task: task, type: "deleted", transcript: transcript)
        task.isDeleted = true
        task.updatedAt = Date()
        save()
        refresh()
        startUndoTimer()
    }

    func undoLastAction() -> Bool {
        guard let event = lastEvent, let task = event.task else { return false }

        switch event.eventType {
        case "created":
            task.isDeleted = true
        case "deleted":
            task.isDeleted = false
        case "status_changed":
            task.status = event.oldValue ?? "backlog"
            if event.oldValue != "done" { task.completedAt = nil }
        case "updated":
            if let field = event.fieldChanged, let oldVal = event.oldValue {
                restoreField(task: task, field: field, value: oldVal)
            }
        default:
            return false
        }

        logEvent(task: task, type: "restored", transcript: "undo")
        task.updatedAt = Date()
        save()
        refresh()
        undoAvailable = false
        return true
    }

    // MARK: - Recurrence

    func createNextRecurrence(for task: TaskItemEntity) -> TaskItemEntity? {
        guard let rule = task.recurrenceRule, let currentDue = task.dueAt else { return nil }

        let nextDue = calculateNextDate(from: currentDue, rule: rule)
        let reminderOffset = task.remindAt.map { currentDue.timeIntervalSince($0) } ?? 1800
        let nextRemind = nextDue.addingTimeInterval(-reminderOffset)

        return createTask(
            title: task.wrappedTitle,
            dueAt: nextDue,
            remindAt: nextRemind,
            priority: task.priority ?? "medium",
            listName: task.list?.name,
            recurrence: rule,
            notes: task.notes,
            tags: task.tags
        )
    }

    private func calculateNextDate(from date: Date, rule: String) -> Date {
        let cal = Calendar.current
        switch rule {
        case "daily":
            return cal.date(byAdding: .day, value: 1, to: date) ?? date
        case "weekly":
            return cal.date(byAdding: .weekOfYear, value: 1, to: date) ?? date
        case "monthly":
            return cal.date(byAdding: .month, value: 1, to: date) ?? date
        default:
            if rule.hasPrefix("weekly:") {
                // weekly:mon,wed,fri — find next matching day
                return cal.date(byAdding: .day, value: 1, to: date) ?? date
            }
            if rule.hasPrefix("monthly:") {
                return cal.date(byAdding: .month, value: 1, to: date) ?? date
            }
            return cal.date(byAdding: .day, value: 1, to: date) ?? date
        }
    }

    // MARK: - Lists

    func findOrCreateList(named name: String) -> TaskListEntity {
        let request: NSFetchRequest<TaskListEntity> = NSFetchRequest(entityName: "TaskListEntity")
        request.predicate = NSPredicate(format: "name ==[cd] %@", name)
        if let existing = try? context.fetch(request).first {
            return existing
        }
        let list = TaskListEntity(context: context)
        list.id = UUID()
        list.name = name
        list.sortOrder = Int16(lists.count)
        list.createdAt = Date()
        return list
    }

    func createList(name: String, colorHex: String? = nil, iconName: String? = nil) -> TaskListEntity {
        let list = TaskListEntity(context: context)
        list.id = UUID()
        list.name = name
        list.colorHex = colorHex
        list.iconName = iconName
        list.sortOrder = Int16(lists.count)
        list.createdAt = Date()
        save()
        refresh()
        return list
    }

    func deleteList(_ list: TaskListEntity) {
        // Move tasks to inbox (nil list)
        for task in list.allTasks {
            task.list = nil
        }
        context.delete(list)
        save()
        refresh()
    }

    func seedDefaultListsIfNeeded() {
        let request: NSFetchRequest<TaskListEntity> = NSFetchRequest(entityName: "TaskListEntity")
        let count = (try? context.count(for: request)) ?? 0
        guard count == 0 else { return }

        let defaults: [(String, String, String)] = [
            ("Work", "#007AFF", "briefcase.fill"),
            ("Home", "#34C759", "house.fill"),
            ("Personal", "#FF9500", "person.fill"),
        ]

        for (i, (name, color, icon)) in defaults.enumerated() {
            let list = TaskListEntity(context: context)
            list.id = UUID()
            list.name = name
            list.colorHex = color
            list.iconName = icon
            list.sortOrder = Int16(i)
            list.createdAt = Date()
        }

        save()
        refresh()
    }

    // MARK: - Event logging

    @discardableResult
    private func logEvent(
        task: TaskItemEntity,
        type: String,
        field: String? = nil,
        old: String? = nil,
        new: String? = nil,
        transcript: String? = nil
    ) -> TaskEventEntity {
        let event = TaskEventEntity(context: context)
        event.id = UUID()
        event.eventType = type
        event.fieldChanged = field
        event.oldValue = old
        event.newValue = new
        event.voiceTranscript = transcript
        event.timestamp = Date()
        event.task = task
        lastEvent = event
        undoAvailable = true
        return event
    }

    private func startUndoTimer() {
        undoTimer?.invalidate()
        undoTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            self?.undoAvailable = false
        }
    }

    private func restoreField(task: TaskItemEntity, field: String, value: String) {
        let formatter = ISO8601DateFormatter()
        switch field {
        case "title": task.title = value
        case "priority": task.priority = value
        case "dueAt": task.dueAt = formatter.date(from: value)
        case "remindAt": task.remindAt = formatter.date(from: value)
        case "list":
            task.list = findOrCreateList(named: value)
        default: break
        }
    }

    private func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("Core Data save error: \(error)")
        }
    }
}
