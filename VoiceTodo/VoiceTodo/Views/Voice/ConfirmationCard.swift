import SwiftUI

struct ConfirmationCard: View {
    let command: ParsedCommand
    let onConfirm: () -> Void
    let onEdit: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Image(systemName: intentIcon)
                    .font(.title2)
                    .foregroundStyle(.blue)
                Text(command.intent.displayName)
                    .font(.title3)
                    .fontWeight(.semibold)
                Spacer()
                confidenceBadge
            }

            Divider()

            // Fields
            VStack(alignment: .leading, spacing: 10) {
                if let title = command.title ?? command.targetTitle {
                    fieldRow(icon: "text.alignleft", label: "Task", value: title)
                }
                if let due = command.dueAt {
                    fieldRow(icon: "calendar", label: "Due", value: formatDate(due))
                }
                if let remind = command.remindAt {
                    fieldRow(icon: "bell.fill", label: "Remind", value: formatDate(remind))
                }
                if let priority = command.priority, priority != "medium" {
                    fieldRow(icon: priorityIcon(priority), label: "Priority", value: priority.capitalized)
                }
                if let list = command.list {
                    fieldRow(icon: "folder.fill", label: "List", value: list)
                }
                if let status = command.newStatus {
                    fieldRow(icon: "circle.fill", label: "Status", value: statusDisplay(status))
                }
                if let recurrence = command.recurrence {
                    fieldRow(icon: "repeat", label: "Repeats", value: recurrence.capitalized)
                }
                if let snooze = command.snoozeDurationMinutes {
                    fieldRow(icon: "clock.fill", label: "Snooze", value: "\(snooze) minutes")
                }
                if let filter = command.queryFilter {
                    fieldRow(icon: "magnifyingglass", label: "Filter", value: filter.replacingOccurrences(of: "_", with: " ").capitalized)
                }
            }

            Divider()

            // Action buttons
            HStack(spacing: 12) {
                Button {
                    onCancel()
                } label: {
                    Text("Cancel")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.systemGray5)))
                }
                .buttonStyle(.plain)

                Button {
                    onEdit()
                } label: {
                    Text("Edit")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 10).stroke(.blue))
                }
                .buttonStyle(.plain)

                Button {
                    let feedback = UIImpactFeedbackGenerator(style: .medium)
                    feedback.impactOccurred()
                    onConfirm()
                } label: {
                    Text("Confirm")
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(.blue))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Confirm command")
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, y: 5)
        )
        .padding(.horizontal)
    }

    private func fieldRow(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 60, alignment: .leading)
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
            Spacer()
        }
    }

    private var confidenceBadge: some View {
        let pct = Int(command.confidence * 100)
        let color: Color = command.confidence > 0.8 ? .green :
                           command.confidence > 0.6 ? .orange : .red
        return Text("\(pct)%")
            .font(.caption2)
            .fontWeight(.bold)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
            .accessibilityLabel("Confidence: \(pct) percent")
    }

    private var intentIcon: String {
        switch command.intent {
        case .createTask: return "plus.circle.fill"
        case .updateTask: return "pencil.circle.fill"
        case .changeStatus: return "arrow.triangle.2.circlepath"
        case .queryTasks: return "magnifyingglass.circle.fill"
        case .deleteTask: return "trash.circle.fill"
        case .undo: return "arrow.uturn.backward.circle.fill"
        case .snooze: return "clock.fill"
        }
    }

    private func priorityIcon(_ priority: String) -> String {
        switch priority {
        case "urgent": return "exclamationmark.2"
        case "high": return "arrow.up"
        case "low": return "arrow.down"
        default: return "minus"
        }
    }

    private func statusDisplay(_ status: String) -> String {
        switch status {
        case "in_progress": return "In Progress"
        case "done": return "Done"
        case "blocked": return "Blocked"
        default: return status.capitalized
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
