import SwiftUI

@main
struct VoiceTodoApp: App {
    let persistenceController = PersistenceController.shared

    @StateObject private var taskStore: TaskStore
    @StateObject private var notificationManager = NotificationManager()
    @StateObject private var voiceManager = VoiceManager()
    @StateObject private var appState = AppState()

    init() {
        let store = TaskStore(context: PersistenceController.shared.container.viewContext)
        _taskStore = StateObject(wrappedValue: store)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if appState.hasCompletedOnboarding {
                    MainTabView()
                } else {
                    OnboardingView()
                }
            }
            .environmentObject(taskStore)
            .environmentObject(notificationManager)
            .environmentObject(voiceManager)
            .environmentObject(appState)
            .environment(\.managedObjectContext, persistenceController.container.viewContext)
            .onAppear {
                notificationManager.configure()
                taskStore.seedDefaultListsIfNeeded()
            }
        }
    }
}

class AppState: ObservableObject {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    @AppStorage("quietHoursEnabled") var quietHoursEnabled = false
    @AppStorage("quietHoursStart") var quietHoursStart: Int = 22 // 10pm
    @AppStorage("quietHoursEnd") var quietHoursEnd: Int = 7     // 7am
    @AppStorage("defaultReminderOffset") var defaultReminderOffset: Int = 30 // minutes
    @AppStorage("overdueEscalationEnabled") var overdueEscalationEnabled = true
}
