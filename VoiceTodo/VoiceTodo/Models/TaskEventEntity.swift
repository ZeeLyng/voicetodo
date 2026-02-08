import CoreData
import Foundation

@objc(TaskEventEntity)
public class TaskEventEntity: NSManagedObject, Identifiable {
    @NSManaged public var id: UUID?
    @NSManaged public var eventType: String?
    @NSManaged public var fieldChanged: String?
    @NSManaged public var oldValue: String?
    @NSManaged public var newValue: String?
    @NSManaged public var voiceTranscript: String?
    @NSManaged public var timestamp: Date?

    @NSManaged public var task: TaskItemEntity?
}

extension TaskEventEntity {
    var wrappedEventType: String { eventType ?? "unknown" }

    var displayDescription: String {
        switch eventType {
        case "created": return "Task created"
        case "updated": return "Changed \(fieldChanged ?? "field") to \(newValue ?? "unknown")"
        case "status_changed": return "Status: \(oldValue ?? "?") → \(newValue ?? "?")"
        case "deleted": return "Task deleted"
        case "restored": return "Task restored (undo)"
        default: return eventType ?? "Unknown event"
        }
    }
}
