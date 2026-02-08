// NOTE: In a real Xcode project, this would be a .xcdatamodeld file.
// This file programmatically defines the same Core Data model so you can
// create the .xcdatamodeld in Xcode or use this as the NSManagedObjectModel.
//
// To use in Xcode:
//   1. Create VoiceTodo.xcdatamodeld
//   2. Add entities: TaskItemEntity, TaskListEntity, TaskEventEntity, NotificationScheduleEntity
//   3. Match attributes and relationships below
//   4. Generate NSManagedObject subclasses (or use the manual ones in this project)

import CoreData

extension NSManagedObjectModel {
    static func voiceTodoModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        // MARK: - TaskListEntity
        let taskListEntity = NSEntityDescription()
        taskListEntity.name = "TaskListEntity"
        taskListEntity.managedObjectClassName = "TaskListEntity"
        taskListEntity.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("name", .stringAttributeType),
            attribute("colorHex", .stringAttributeType, optional: true),
            attribute("iconName", .stringAttributeType, optional: true),
            attribute("sortOrder", .integer16AttributeType, defaultValue: 0),
            attribute("createdAt", .dateAttributeType),
        ]

        // MARK: - TaskItemEntity
        let taskItemEntity = NSEntityDescription()
        taskItemEntity.name = "TaskItemEntity"
        taskItemEntity.managedObjectClassName = "TaskItemEntity"
        taskItemEntity.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("title", .stringAttributeType),
            attribute("notes", .stringAttributeType, optional: true),
            attribute("status", .stringAttributeType, defaultValue: "backlog"),
            attribute("progressPercent", .integer16AttributeType, optional: true),
            attribute("priority", .stringAttributeType, defaultValue: "medium"),
            attribute("dueAt", .dateAttributeType, optional: true),
            attribute("remindAt", .dateAttributeType, optional: true),
            attribute("recurrenceRule", .stringAttributeType, optional: true),
            attribute("tags", .stringAttributeType, optional: true),
            attribute("createdAt", .dateAttributeType),
            attribute("updatedAt", .dateAttributeType),
            attribute("completedAt", .dateAttributeType, optional: true),
            attribute("isDeleted", .booleanAttributeType, defaultValue: false),
        ]

        // MARK: - TaskEventEntity
        let taskEventEntity = NSEntityDescription()
        taskEventEntity.name = "TaskEventEntity"
        taskEventEntity.managedObjectClassName = "TaskEventEntity"
        taskEventEntity.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("eventType", .stringAttributeType),
            attribute("fieldChanged", .stringAttributeType, optional: true),
            attribute("oldValue", .stringAttributeType, optional: true),
            attribute("newValue", .stringAttributeType, optional: true),
            attribute("voiceTranscript", .stringAttributeType, optional: true),
            attribute("timestamp", .dateAttributeType),
        ]

        // MARK: - NotificationScheduleEntity
        let notifEntity = NSEntityDescription()
        notifEntity.name = "NotificationScheduleEntity"
        notifEntity.managedObjectClassName = "NotificationScheduleEntity"
        notifEntity.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("notificationIdentifier", .stringAttributeType),
            attribute("scheduledAt", .dateAttributeType),
            attribute("deliveredAt", .dateAttributeType, optional: true),
            attribute("snoozedUntil", .dateAttributeType, optional: true),
            attribute("snoozeCount", .integer16AttributeType, defaultValue: 0),
            attribute("statusValue", .stringAttributeType, defaultValue: "pending"),
            attribute("isOverdueEscalation", .booleanAttributeType, defaultValue: false),
        ]

        // MARK: - Relationships
        let listToTasks = NSRelationshipDescription()
        listToTasks.name = "tasks"
        listToTasks.destinationEntity = taskItemEntity
        listToTasks.isOptional = true
        listToTasks.maxCount = 0 // to-many
        listToTasks.deleteRule = .nullifyDeleteRule

        let taskToList = NSRelationshipDescription()
        taskToList.name = "list"
        taskToList.destinationEntity = taskListEntity
        taskToList.isOptional = true
        taskToList.maxCount = 1
        taskToList.deleteRule = .nullifyDeleteRule

        listToTasks.inverseRelationship = taskToList
        taskToList.inverseRelationship = listToTasks

        let taskToEvents = NSRelationshipDescription()
        taskToEvents.name = "events"
        taskToEvents.destinationEntity = taskEventEntity
        taskToEvents.isOptional = true
        taskToEvents.maxCount = 0
        taskToEvents.deleteRule = .cascadeDeleteRule

        let eventToTask = NSRelationshipDescription()
        eventToTask.name = "task"
        eventToTask.destinationEntity = taskItemEntity
        eventToTask.isOptional = true
        eventToTask.maxCount = 1
        eventToTask.deleteRule = .nullifyDeleteRule

        taskToEvents.inverseRelationship = eventToTask
        eventToTask.inverseRelationship = taskToEvents

        let taskToNotifs = NSRelationshipDescription()
        taskToNotifs.name = "notifications"
        taskToNotifs.destinationEntity = notifEntity
        taskToNotifs.isOptional = true
        taskToNotifs.maxCount = 0
        taskToNotifs.deleteRule = .cascadeDeleteRule

        let notifToTask = NSRelationshipDescription()
        notifToTask.name = "task"
        notifToTask.destinationEntity = taskItemEntity
        notifToTask.isOptional = true
        notifToTask.maxCount = 1
        notifToTask.deleteRule = .nullifyDeleteRule

        taskToNotifs.inverseRelationship = notifToTask
        notifToTask.inverseRelationship = taskToNotifs

        // Add relationships to entities
        taskListEntity.properties.append(listToTasks)
        taskItemEntity.properties.append(contentsOf: [taskToList, taskToEvents, taskToNotifs])
        taskEventEntity.properties.append(eventToTask)
        notifEntity.properties.append(notifToTask)

        model.entities = [taskListEntity, taskItemEntity, taskEventEntity, notifEntity]
        return model
    }

    private static func attribute(
        _ name: String,
        _ type: NSAttributeType,
        optional: Bool = false,
        defaultValue: Any? = nil
    ) -> NSAttributeDescription {
        let attr = NSAttributeDescription()
        attr.name = name
        attr.attributeType = type
        attr.isOptional = optional
        if let dv = defaultValue {
            attr.defaultValue = dv
        }
        return attr
    }
}
