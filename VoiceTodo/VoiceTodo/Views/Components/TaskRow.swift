import SwiftUI

struct TaskRow: View {
    @ObservedObject var task: TaskItemEntity
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager

    var body: some View {
        HStack(spacing: 12) {
            // Status circle button
            Button {
                withAnimation(.spring(response: 0.3)) {
                    if task.wrappedStatus == .done {
                        taskStore.changeStatus(task, to: .backlog)
                    } else {
                        taskStore.changeStatus(task, to: .done)
                        notificationManager.cancelReminders(for: task)
                    }
                }
            } label: {
                Image(systemName: task.wrappedStatus.iconName)
                    .font(.title3)
                    .foregroundStyle(statusColor)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.wrappedStatus == .done ? "Mark incomplete" : "Mark complete")

            VStack(alignment: .leading, spacing: 4) {
                Text(task.wrappedTitle)
                    .font(.body)
                    .strikethrough(task.wrappedStatus == .done)
                    .foregroundStyle(task.wrappedStatus == .done ? .secondary : .primary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    // Priority badge
                    if task.wrappedPriority != .medium {
                        Label(task.wrappedPriority.displayName, systemImage: task.wrappedPriority.iconName)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundStyle(priorityColor)
                    }

                    // Due date
                    if let due = task.dueAt {
                        Label(due.shortRelative, systemImage: "calendar")
                            .font(.caption2)
                            .foregroundStyle(task.isOverdue ? .red : .secondary)
                    }

                    // List badge
                    if let list = task.list {
                        Label(list.wrappedName, systemImage: list.wrappedIcon)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    // Recurrence indicator
                    if task.recurrenceRule != nil {
                        Image(systemName: "repeat")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            // Status badge for non-standard states
            if task.wrappedStatus == .inProgress || task.wrappedStatus == .blocked {
                Text(task.wrappedStatus.displayName)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(statusColor.opacity(0.15))
                    .foregroundStyle(statusColor)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(task.wrappedTitle), \(task.wrappedPriority.displayName) priority, \(task.wrappedStatus.displayName)")
        .accessibilityValue(task.dueAt.map { "Due \($0.relativeDescription)" } ?? "No due date")
        .accessibilityHint("Double-tap to view details")
    }

    private var statusColor: Color {
        switch task.wrappedStatus {
        case .backlog: return .gray
        case .inProgress: return .blue
        case .blocked: return .orange
        case .done: return .green
        }
    }

    private var priorityColor: Color {
        switch task.wrappedPriority {
        case .low: return .blue
        case .medium: return .primary
        case .high: return .orange
        case .urgent: return .red
        }
    }
}

extension Date {
    var shortRelative: String {
        let cal = Calendar.current
        if cal.isDateInToday(self) {
            let formatter = DateFormatter()
            formatter.dateFormat = "h:mm a"
            return formatter.string(from: self)
        } else if cal.isDateInTomorrow(self) {
            return "Tomorrow"
        } else if cal.isDateInYesterday(self) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: self)
        }
    }
}
