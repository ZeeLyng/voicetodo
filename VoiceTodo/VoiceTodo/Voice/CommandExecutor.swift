import Foundation
import Combine

enum ExecutionResult {
    case success(String)           // confirmation message
    case needsClarification(String) // question to ask
    case disambiguation([TaskItemEntity]) // multiple matches
    case error(String)
    case queryResult([TaskItemEntity], String) // tasks + label
}

class CommandExecutor: ObservableObject {
    let taskStore: TaskStore
    let notificationManager: NotificationManager
    let parser = CommandParser()

    @Published var lastResult: ExecutionResult?

    init(taskStore: TaskStore, notificationManager: NotificationManager) {
        self.taskStore = taskStore
        self.notificationManager = notificationManager
        parser.setListNames(taskStore.lists.map { $0.wrappedName })
    }

    func execute(_ command: ParsedCommand) -> ExecutionResult {
        // Update parser with current list names
        parser.setListNames(taskStore.lists.map { $0.wrappedName })

        switch command.intent {
        case .createTask:
            return executeCreate(command)
        case .updateTask:
            return executeUpdate(command)
        case .changeStatus:
            return executeStatusChange(command)
        case .queryTasks:
            return executeQuery(command)
        case .deleteTask:
            return executeDelete(command)
        case .undo:
            return executeUndo()
        case .snooze:
            return executeSnooze(command)
        }
    }

    // MARK: - Create

    private func executeCreate(_ cmd: ParsedCommand) -> ExecutionResult {
        guard let title = cmd.title, !title.isEmpty else {
            return .needsClarification("What should I call this task?")
        }

        let task = taskStore.createTask(
            title: title,
            dueAt: cmd.dueAt,
            remindAt: cmd.remindAt,
            priority: cmd.priority ?? "medium",
            listName: cmd.list,
            status: cmd.newStatus ?? "backlog",
            recurrence: cmd.recurrence,
            notes: cmd.notes
        )

        // Schedule notification
        if let remindAt = task.remindAt ?? task.dueAt {
            notificationManager.scheduleReminder(for: task, at: remindAt)
        }

        var confirmation = "Created: \"\(title)\""
        if let due = cmd.dueAt {
            confirmation += " — due \(due.relativeDescription)"
        }
        if let list = cmd.list {
            confirmation += " in \(list)"
        }

        return .success(confirmation)
    }

    // MARK: - Update

    private func executeUpdate(_ cmd: ParsedCommand) -> ExecutionResult {
        guard let target = cmd.targetTitle else {
            return .needsClarification("Which task do you want to update?")
        }

        let matches = taskStore.fetchTasks(matching: target)
        guard !matches.isEmpty else {
            return .error("No task found matching \"\(target)\"")
        }
        if matches.count > 1 {
            return .disambiguation(matches)
        }

        let task = matches[0]
        taskStore.updateTask(
            task,
            dueAt: cmd.dueAt.map { Optional($0) },
            remindAt: cmd.remindAt.map { Optional($0) },
            priority: cmd.priority,
            listName: cmd.list,
            progressPercent: cmd.progressPercent
        )

        // Reschedule notification if due/remind changed
        if cmd.dueAt != nil || cmd.remindAt != nil {
            notificationManager.cancelReminders(for: task)
            if let remindAt = task.remindAt ?? task.dueAt {
                notificationManager.scheduleReminder(for: task, at: remindAt)
            }
        }

        return .success("Updated \"\(task.wrappedTitle)\"")
    }

    // MARK: - Status Change

    private func executeStatusChange(_ cmd: ParsedCommand) -> ExecutionResult {
        guard let target = cmd.targetTitle else {
            return .needsClarification("Which task?")
        }
        guard let statusStr = cmd.newStatus, let status = TaskStatus(rawValue: statusStr) else {
            return .needsClarification("What status should I set?")
        }

        let matches = taskStore.fetchTasks(matching: target)
        guard !matches.isEmpty else {
            return .error("No task found matching \"\(target)\"")
        }
        if matches.count > 1 {
            return .disambiguation(matches)
        }

        let task = matches[0]
        taskStore.changeStatus(task, to: status)

        if status == .done {
            notificationManager.cancelReminders(for: task)

            // Handle recurrence
            if task.recurrenceRule != nil {
                if let nextTask = taskStore.createNextRecurrence(for: task) {
                    if let remindAt = nextTask.remindAt ?? nextTask.dueAt {
                        notificationManager.scheduleReminder(for: nextTask, at: remindAt)
                    }
                    return .success("Completed \"\(task.wrappedTitle)\" — next occurrence created")
                }
            }
        }

        return .success("\"\(task.wrappedTitle)\" → \(status.displayName)")
    }

    // MARK: - Query

    private func executeQuery(_ cmd: ParsedCommand) -> ExecutionResult {
        let filter = cmd.queryFilter ?? "all"
        let tasks = taskStore.fetchTasksByFilter(filter, list: cmd.list, priority: cmd.priority)

        var label = ""
        switch filter {
        case "today": label = "Today's tasks"
        case "overdue": label = "Overdue tasks"
        case "this_week": label = "This week"
        default: label = "All tasks"
        }
        if let list = cmd.list { label += " in \(list)" }
        if let pri = cmd.priority { label += " (\(pri) priority)" }

        return .queryResult(tasks, label)
    }

    // MARK: - Delete

    private func executeDelete(_ cmd: ParsedCommand) -> ExecutionResult {
        guard let target = cmd.targetTitle else {
            return .needsClarification("Which task should I delete?")
        }

        let matches = taskStore.fetchTasks(matching: target)
        guard !matches.isEmpty else {
            return .error("No task found matching \"\(target)\"")
        }
        if matches.count > 1 {
            return .disambiguation(matches)
        }

        let task = matches[0]
        notificationManager.cancelReminders(for: task)
        taskStore.softDelete(task)

        return .success("Deleted \"\(task.wrappedTitle)\" — tap Undo within 10s to restore")
    }

    // MARK: - Undo

    private func executeUndo() -> ExecutionResult {
        if taskStore.undoLastAction() {
            return .success("Undone!")
        } else {
            return .error("Nothing to undo")
        }
    }

    // MARK: - Snooze

    private func executeSnooze(_ cmd: ParsedCommand) -> ExecutionResult {
        guard let target = cmd.targetTitle else {
            return .needsClarification("Which task should I snooze?")
        }

        let matches = taskStore.fetchTasks(matching: target)
        guard !matches.isEmpty else {
            return .error("No task found matching \"\(target)\"")
        }
        if matches.count > 1 {
            return .disambiguation(matches)
        }

        let task = matches[0]
        let minutes = cmd.snoozeDurationMinutes ?? 15
        let snoozeUntil = Date().addingTimeInterval(Double(minutes) * 60)

        notificationManager.snooze(task: task, until: snoozeUntil)

        return .success("Snoozed \"\(task.wrappedTitle)\" for \(minutes) minutes")
    }
}

// MARK: - Date helper

extension Date {
    var relativeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}
