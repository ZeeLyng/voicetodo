import CoreData
import Foundation

@objc(NotificationScheduleEntity)
public class NotificationScheduleEntity: NSManagedObject, Identifiable {
    @NSManaged public var id: UUID?
    @NSManaged public var notificationIdentifier: String?
    @NSManaged public var scheduledAt: Date?
    @NSManaged public var deliveredAt: Date?
    @NSManaged public var snoozedUntil: Date?
    @NSManaged public var snoozeCount: Int16
    @NSManaged public var statusValue: String?
    @NSManaged public var isOverdueEscalation: Bool

    @NSManaged public var task: TaskItemEntity?
}

extension NotificationScheduleEntity {
    var wrappedStatus: NotifStatus {
        NotifStatus(rawValue: statusValue ?? "pending") ?? .pending
    }
}

enum NotifStatus: String {
    case pending, delivered, snoozed, canceled
}
