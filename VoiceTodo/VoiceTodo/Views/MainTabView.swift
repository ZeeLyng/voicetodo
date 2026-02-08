import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0
    @State private var showVoiceSheet = false
    @State private var navigateToTaskId: UUID?

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                NavigationStack {
                    TodayView(navigateToTaskId: $navigateToTaskId)
                }
                .tabItem {
                    Label("Today", systemImage: "sun.max.fill")
                }
                .tag(0)

                NavigationStack {
                    InboxView(navigateToTaskId: $navigateToTaskId)
                }
                .tabItem {
                    Label("Inbox", systemImage: "tray.fill")
                }
                .tag(1)

                NavigationStack {
                    ListsView(navigateToTaskId: $navigateToTaskId)
                }
                .tabItem {
                    Label("Lists", systemImage: "list.bullet")
                }
                .tag(2)

                NavigationStack {
                    SettingsView()
                }
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
            }

            // Floating mic button
            FloatingMicButton(showVoiceSheet: $showVoiceSheet)
                .padding(.bottom, 60)
        }
        .sheet(isPresented: $showVoiceSheet) {
            VoiceInputSheet()
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(TaskStore(context: PersistenceController.preview.container.viewContext))
        .environmentObject(NotificationManager())
        .environmentObject(VoiceManager())
        .environmentObject(AppState())
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
