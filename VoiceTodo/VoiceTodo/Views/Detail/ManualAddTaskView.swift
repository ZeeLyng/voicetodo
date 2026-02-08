import SwiftUI

struct ManualAddTaskView: View {
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var priority: TaskPriority = .medium
    @State private var selectedList: TaskListEntity?
    @State private var hasDueDate = false
    @State private var dueDate = Date()
    @State private var hasReminder = false
    @State private var reminderDate = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What do you need to do?", text: $title)
                        .font(.headline)

                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section {
                    Picker("Priority", selection: $priority) {
                        ForEach(TaskPriority.allCases) { p in
                            Label(p.displayName, systemImage: p.iconName).tag(p)
                        }
                    }

                    Picker("List", selection: $selectedList) {
                        Text("Inbox").tag(TaskListEntity?.none)
                        ForEach(taskStore.lists, id: \.id) { list in
                            Label(list.wrappedName, systemImage: list.wrappedIcon)
                                .tag(Optional(list))
                        }
                    }
                }

                Section {
                    Toggle("Due Date", isOn: $hasDueDate.animation())
                    if hasDueDate {
                        DatePicker("Due", selection: $dueDate)
                    }

                    Toggle("Reminder", isOn: $hasReminder.animation())
                    if hasReminder {
                        DatePicker("Remind at", selection: $reminderDate)
                    }
                }
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        guard !title.isEmpty else { return }
                        let task = taskStore.createTask(
                            title: title,
                            dueAt: hasDueDate ? dueDate : nil,
                            remindAt: hasReminder ? reminderDate : nil,
                            priority: priority.rawValue,
                            listName: selectedList?.name
                        )
                        if let remind = task.remindAt ?? task.dueAt {
                            notificationManager.scheduleReminder(for: task, at: remind)
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.isEmpty)
                }
            }
        }
    }
}
