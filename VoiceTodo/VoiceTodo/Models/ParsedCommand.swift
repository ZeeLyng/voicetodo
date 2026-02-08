import Foundation

struct ParsedCommand: Codable, Equatable {
    var intent: CommandIntent
    var title: String?
    var targetTitle: String?
    var dueAt: Date?
    var remindAt: Date?
    var priority: String?
    var list: String?
    var newStatus: String?
    var recurrence: String?
    var notes: String?
    var progressPercent: Int?
    var snoozeDurationMinutes: Int?
    var queryFilter: String?
    var confidence: Double
    var needsClarification: Bool
    var clarifyingQuestion: String?

    static let empty = ParsedCommand(
        intent: .createTask,
        confidence: 0,
        needsClarification: false
    )
}

enum CommandIntent: String, Codable {
    case createTask = "create_task"
    case updateTask = "update_task"
    case changeStatus = "change_status"
    case queryTasks = "query_tasks"
    case deleteTask = "delete_task"
    case undo = "undo"
    case snooze = "snooze"

    var displayName: String {
        switch self {
        case .createTask: return "Create Task"
        case .updateTask: return "Update Task"
        case .changeStatus: return "Change Status"
        case .queryTasks: return "Search Tasks"
        case .deleteTask: return "Delete Task"
        case .undo: return "Undo"
        case .snooze: return "Snooze"
        }
    }
}
