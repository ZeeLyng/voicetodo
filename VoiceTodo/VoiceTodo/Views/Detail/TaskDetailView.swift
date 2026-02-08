import SwiftUI

struct TaskDetailView: View {
    @ObservedObject var task: TaskItemEntity
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) private var dismiss

    @State private var editedTitle: String = ""
    @State private var editedNotes: String = ""
    @State private var editedStatus: TaskStatus = .backlog
    @State private var editedPriority: TaskPriority = .medium
    @State private var editedDueDate: Date = Date()
    @State private var hasDueDate: Bool = false
    @State private var editedRemindDate: Date = Date()
    @State private var hasReminder: Bool = false
    @State private var editedProgress: Double = 0
    @State private var showHistory = false

    var body: some View {
        Form {
            // Title
            Section {
                TextField("Task title", text: $editedTitle)
                    .font(.headline)

                TextField("Notes", text: $editedNotes, axis: .vertical)
                    .lineLimit(3...6)
            }

            // Status & Priority
            Section {
                Picker("Status", selection: $editedStatus) {
                    ForEach(TaskStatus.allCases) { status in
                        Label(status.displayName, systemImage: status.iconName)
                            .tag(status)
                    }
                }

                Picker("Priority", selection: $editedPriority) {
                    ForEach(TaskPriority.allCases) { priority in
                        Label(priority.displayName, systemImage: priority.iconName)
                            .tag(priority)
                    }
                }

                VStack(alignment: .leading) {
                    HStack {
                        Text("Progress")
                        Spacer()
                        Text("\(Int(editedProgress))%")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $editedProgress, in: 0...100, step: 5)
                        .accessibilityLabel("Task progress: \(Int(editedProgress)) percent")
                }
            }

            // Dates
            Section {
                Toggle("Due Date", isOn: $hasDueDate.animation())
                if hasDueDate {
                    DatePicker("Due", selection: $editedDueDate)
                        .datePickerStyle(.compact)
                }

                Toggle("Reminder", isOn: $hasReminder.animation())
                if hasReminder {
                    DatePicker("Remind at", selection: $editedRemindDate)
                        .datePickerStyle(.compact)
                }
            }

            // List
            Section {
                Picker("List", selection: Binding(
                    get: { task.list?.wrappedName ?? "Inbox" },
                    set: { newValue in
                        if newValue == "Inbox" {
                            task.list = nil
                        } else {
                            task.list = taskStore.findOrCreateList(named: newValue)
                        }
                    }
                )) {
                    Text("Inbox").tag("Inbox")
                    ForEach(taskStore.lists, id: \.id) { list in
                        Label(list.wrappedName, systemImage: list.wrappedIcon)
                            .tag(list.wrappedName)
                    }
                }
            }

            // Recurrence
            if let rule = task.recurrenceRule {
                Section("Recurrence") {
                    HStack {
                        Image(systemName: "repeat")
                        Text(rule.capitalized)
                    }
                    .foregroundStyle(.secondary)
                }
            }

            // Tags
            if let tags = task.tags, !tags.isEmpty {
                Section("Tags") {
                    FlowLayout(tags: tags.components(separatedBy: ","))
                }
            }

            // History
            Section {
                DisclosureGroup("History (\(task.eventsArray.count) events)", isExpanded: $showHistory) {
                    ForEach(task.eventsArray, id: \.id) { event in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.displayDescription)
                                    .font(.caption)
                                if let time = event.timestamp {
                                    Text(time, style: .relative)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            // Danger zone
            Section {
                Button(role: .destructive) {
                    notificationManager.cancelReminders(for: task)
                    taskStore.softDelete(task)
                    dismiss()
                } label: {
                    Label("Delete Task", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Task Details")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadTask() }
        .onDisappear { saveChanges() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") {
                    saveChanges()
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
    }

    private func loadTask() {
        editedTitle = task.wrappedTitle
        editedNotes = task.notes ?? ""
        editedStatus = task.wrappedStatus
        editedPriority = task.wrappedPriority
        editedProgress = Double(task.progressPercent)
        hasDueDate = task.dueAt != nil
        editedDueDate = task.dueAt ?? Date()
        hasReminder = task.remindAt != nil
        editedRemindDate = task.remindAt ?? Date()
    }

    private func saveChanges() {
        let newDue: Date? = hasDueDate ? editedDueDate : nil
        let newRemind: Date? = hasReminder ? editedRemindDate : nil

        taskStore.updateTask(
            task,
            title: editedTitle != task.wrappedTitle ? editedTitle : nil,
            dueAt: newDue != task.dueAt ? Optional(newDue) : nil,
            remindAt: newRemind != task.remindAt ? Optional(newRemind) : nil,
            priority: editedPriority.rawValue != task.priority ? editedPriority.rawValue : nil,
            status: editedStatus.rawValue != task.status ? editedStatus.rawValue : nil,
            notes: editedNotes != (task.notes ?? "") ? editedNotes : nil,
            progressPercent: Int(editedProgress) != Int(task.progressPercent) ? Int(editedProgress) : nil
        )

        // Reschedule notifications if dates changed
        if newDue != task.dueAt || newRemind != task.remindAt {
            notificationManager.cancelReminders(for: task)
            if let remind = newRemind ?? newDue {
                notificationManager.scheduleReminder(for: task, at: remind)
            }
        }
    }
}

// Simple flow layout for tags
struct FlowLayout: View {
    let tags: [String]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(tags, id: \.self) { tag in
                Text(tag.trimmingCharacters(in: .whitespaces))
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .foregroundStyle(.blue)
                    .clipShape(Capsule())
            }
        }
    }
}
