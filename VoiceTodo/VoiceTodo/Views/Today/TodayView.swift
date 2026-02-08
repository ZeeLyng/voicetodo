import SwiftUI

struct TodayView: View {
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager
    @Binding var navigateToTaskId: UUID?
    @State private var showAddSheet = false
    @State private var showUndoToast = false
    @State private var undoMessage = ""

    var body: some View {
        Group {
            if taskStore.overdueTasks.isEmpty && taskStore.todayTasks.isEmpty {
                EmptyStateView(
                    icon: "sun.max.fill",
                    title: "All clear!",
                    subtitle: "No tasks due today. Tap the mic button to add one by voice."
                )
            } else {
                List {
                    // Overdue section
                    if !taskStore.overdueTasks.isEmpty {
                        Section {
                            ForEach(taskStore.overdueTasks, id: \.id) { task in
                                NavigationLink(value: task) {
                                    TaskRow(task: task)
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        withAnimation {
                                            taskStore.changeStatus(task, to: .done)
                                            notificationManager.cancelReminders(for: task)
                                        }
                                    } label: {
                                        Label("Done", systemImage: "checkmark")
                                    }
                                    .tint(.green)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        undoMessage = "Deleted \"\(task.wrappedTitle)\""
                                        taskStore.softDelete(task)
                                        notificationManager.cancelReminders(for: task)
                                        withAnimation { showUndoToast = true }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.red)
                                Text("Overdue")
                                    .foregroundStyle(.red)
                                Spacer()
                                Text("\(taskStore.overdueTasks.count)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Due Today section
                    if !taskStore.todayTasks.isEmpty {
                        Section {
                            ForEach(taskStore.todayTasks, id: \.id) { task in
                                NavigationLink(value: task) {
                                    TaskRow(task: task)
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        withAnimation {
                                            taskStore.changeStatus(task, to: .done)
                                            notificationManager.cancelReminders(for: task)
                                        }
                                    } label: {
                                        Label("Done", systemImage: "checkmark")
                                    }
                                    .tint(.green)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        undoMessage = "Deleted \"\(task.wrappedTitle)\""
                                        taskStore.softDelete(task)
                                        notificationManager.cancelReminders(for: task)
                                        withAnimation { showUndoToast = true }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Text("Due Today")
                                Spacer()
                                Text("\(taskStore.todayTasks.count)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Today")
        .navigationDestination(for: TaskItemEntity.self) { task in
            TaskDetailView(task: task)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add task manually")
            }
        }
        .sheet(isPresented: $showAddSheet) {
            ManualAddTaskView()
        }
        .overlay(alignment: .bottom) {
            UndoToast(message: undoMessage, onUndo: {
                _ = taskStore.undoLastAction()
            }, isVisible: $showUndoToast)
            .padding(.bottom, 80)
        }
        .refreshable {
            taskStore.refresh()
        }
    }
}
