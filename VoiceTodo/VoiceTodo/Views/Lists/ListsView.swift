import SwiftUI

struct ListsView: View {
    @EnvironmentObject var taskStore: TaskStore
    @Binding var navigateToTaskId: UUID?
    @State private var showAddList = false
    @State private var newListName = ""

    var body: some View {
        List {
            ForEach(taskStore.lists, id: \.id) { list in
                NavigationLink(value: list) {
                    HStack(spacing: 12) {
                        Image(systemName: list.wrappedIcon)
                            .font(.title3)
                            .foregroundStyle(Color(hex: list.wrappedColor) ?? .blue)
                            .frame(width: 32)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(list.wrappedName)
                                .font(.body)
                                .fontWeight(.medium)

                            Text("\(list.taskCount) active task\(list.taskCount == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
            }
            .onDelete { indexSet in
                for index in indexSet {
                    taskStore.deleteList(taskStore.lists[index])
                }
            }

            // Add list button
            Button {
                showAddList = true
            } label: {
                Label("New List", systemImage: "plus.circle.fill")
                    .foregroundStyle(.blue)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Lists")
        .navigationDestination(for: TaskListEntity.self) { list in
            ListDetailView(list: list)
        }
        .alert("New List", isPresented: $showAddList) {
            TextField("List name", text: $newListName)
            Button("Cancel", role: .cancel) { newListName = "" }
            Button("Create") {
                if !newListName.isEmpty {
                    taskStore.createList(name: newListName)
                    newListName = ""
                }
            }
        } message: {
            Text("Enter a name for your new list")
        }
    }
}

struct ListDetailView: View {
    @ObservedObject var list: TaskListEntity
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager

    var body: some View {
        Group {
            if list.allTasks.isEmpty {
                EmptyStateView(
                    icon: list.wrappedIcon,
                    title: "No tasks in \(list.wrappedName)",
                    subtitle: "Say \"Add task for \(list.wrappedName.lowercased())\" to create one."
                )
            } else {
                List {
                    // Active tasks
                    let active = list.activeTasks
                    if !active.isEmpty {
                        Section("Active") {
                            ForEach(active, id: \.id) { task in
                                NavigationLink(value: task) {
                                    TaskRow(task: task)
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        taskStore.changeStatus(task, to: .done)
                                        notificationManager.cancelReminders(for: task)
                                    } label: {
                                        Label("Done", systemImage: "checkmark")
                                    }
                                    .tint(.green)
                                }
                            }
                        }
                    }

                    // Completed tasks
                    let done = list.allTasks.filter { $0.wrappedStatus == .done }
                    if !done.isEmpty {
                        Section("Completed") {
                            ForEach(done, id: \.id) { task in
                                NavigationLink(value: task) {
                                    TaskRow(task: task)
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle(list.wrappedName)
        .navigationDestination(for: TaskItemEntity.self) { task in
            TaskDetailView(task: task)
        }
    }
}

// MARK: - Color from hex
extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        guard hexSanitized.count == 6,
              let rgb = UInt64(hexSanitized, radix: 16) else { return nil }

        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}
