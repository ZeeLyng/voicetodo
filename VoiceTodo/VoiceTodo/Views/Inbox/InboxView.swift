import SwiftUI

struct InboxView: View {
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager
    @Binding var navigateToTaskId: UUID?
    @State private var showAddSheet = false
    @State private var showUndoToast = false
    @State private var undoMessage = ""

    var body: some View {
        Group {
            if taskStore.inboxTasks.isEmpty {
                EmptyStateView(
                    icon: "tray.fill",
                    title: "Inbox is empty",
                    subtitle: "Tasks without a list or due date appear here. Say \"Add buy milk\" to create one."
                )
            } else {
                List {
                    ForEach(taskStore.inboxTasks, id: \.id) { task in
                        NavigationLink(value: task) {
                            TaskRow(task: task)
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                withAnimation {
                                    taskStore.changeStatus(task, to: .done)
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
                                withAnimation { showUndoToast = true }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Inbox")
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
    }
}
