import CoreData
import Foundation

@objc(TaskListEntity)
public class TaskListEntity: NSManagedObject, Identifiable {
    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var colorHex: String?
    @NSManaged public var iconName: String?
    @NSManaged public var sortOrder: Int16
    @NSManaged public var createdAt: Date?

    @NSManaged public var tasks: NSSet?
}

extension TaskListEntity {
    var wrappedName: String { name ?? "Unnamed" }
    var wrappedIcon: String { iconName ?? "list.bullet" }
    var wrappedColor: String { colorHex ?? "#007AFF" }

    var activeTasks: [TaskItemEntity] {
        let set = tasks as? Set<TaskItemEntity> ?? []
        return set
            .filter { !$0.isDeleted && $0.wrappedStatus != .done }
            .sorted { ($0.dueAt ?? .distantFuture) < ($1.dueAt ?? .distantFuture) }
    }

    var allTasks: [TaskItemEntity] {
        let set = tasks as? Set<TaskItemEntity> ?? []
        return set
            .filter { !$0.isDeleted }
            .sorted { ($0.dueAt ?? .distantFuture) < ($1.dueAt ?? .distantFuture) }
    }

    var taskCount: Int { activeTasks.count }
}
