import CoreData
import Foundation

@objc(TaskItemEntity)
public class TaskItemEntity: NSManagedObject, Identifiable {
    @NSManaged public var id: UUID?
    @NSManaged public var title: String?
    @NSManaged public var notes: String?
    @NSManaged public var status: String?
    @NSManaged public var progressPercent: Int16
    @NSManaged public var priority: String?
    @NSManaged public var dueAt: Date?
    @NSManaged public var remindAt: Date?
    @NSManaged public var recurrenceRule: String?
    @NSManaged public var tags: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var updatedAt: Date?
    @NSManaged public var completedAt: Date?
    @NSManaged public var isDeleted: Bool

    @NSManaged public var list: TaskListEntity?
    @NSManaged public var events: NSSet?
    @NSManaged public var notifications: NSSet?
}

// MARK: - Convenience
extension TaskItemEntity {
    var wrappedTitle: String { title ?? "Untitled" }
    var wrappedStatus: TaskStatus { TaskStatus(rawValue: status ?? "backlog") ?? .backlog }
    var wrappedPriority: TaskPriority { TaskPriority(rawValue: priority ?? "medium") ?? .medium }
    var listName: String { list?.name ?? "Inbox" }

    var isOverdue: Bool {
        guard let due = dueAt, wrappedStatus != .done else { return false }
        return due < Date()
    }

    var isDueToday: Bool {
        guard let due = dueAt else { return false }
        return Calendar.current.isDateInToday(due)
    }

    var eventsArray: [TaskEventEntity] {
        let set = events as? Set<TaskEventEntity> ?? []
        return set.sorted { ($0.timestamp ?? .distantPast) > ($1.timestamp ?? .distantPast) }
    }

    var notificationsArray: [NotificationScheduleEntity] {
        let set = notifications as? Set<NotificationScheduleEntity> ?? []
        return set.sorted { ($0.scheduledAt ?? .distantPast) > ($1.scheduledAt ?? .distantPast) }
    }
}

// MARK: - Enums
enum TaskStatus: String, CaseIterable, Identifiable {
    case backlog
    case inProgress = "in_progress"
    case blocked
    case done

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .backlog: return "Backlog"
        case .inProgress: return "In Progress"
        case .blocked: return "Blocked"
        case .done: return "Done"
        }
    }

    var iconName: String {
        switch self {
        case .backlog: return "circle"
        case .inProgress: return "circle.lefthalf.filled"
        case .blocked: return "exclamationmark.circle"
        case .done: return "checkmark.circle.fill"
        }
    }

    var color: String {
        switch self {
        case .backlog: return "gray"
        case .inProgress: return "blue"
        case .blocked: return "orange"
        case .done: return "green"
        }
    }
}

enum TaskPriority: String, CaseIterable, Identifiable {
    case low, medium, high, urgent

    var id: String { rawValue }

    var displayName: String { rawValue.capitalized }

    var sortOrder: Int {
        switch self {
        case .urgent: return 0
        case .high: return 1
        case .medium: return 2
        case .low: return 3
        }
    }

    var iconName: String {
        switch self {
        case .low: return "arrow.down"
        case .medium: return "minus"
        case .high: return "arrow.up"
        case .urgent: return "exclamationmark.2"
        }
    }

    var colorName: String {
        switch self {
        case .low: return "blue"
        case .medium: return "primary"
        case .high: return "orange"
        case .urgent: return "red"
        }
    }
}
