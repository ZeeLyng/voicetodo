import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var notificationManager: NotificationManager
    @State private var pendingNotificationCount = 0

    var body: some View {
        Form {
            // Notifications
            Section {
                Toggle("Quiet Hours", isOn: $appState.quietHoursEnabled)

                if appState.quietHoursEnabled {
                    HStack {
                        Text("Start")
                        Spacer()
                        Picker("", selection: $appState.quietHoursStart) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(formatHour(hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                    }

                    HStack {
                        Text("End")
                        Spacer()
                        Picker("", selection: $appState.quietHoursEnd) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(formatHour(hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                    }
                }

                Picker("Default Reminder", selection: $appState.defaultReminderOffset) {
                    Text("At due time").tag(0)
                    Text("5 min before").tag(5)
                    Text("15 min before").tag(15)
                    Text("30 min before").tag(30)
                    Text("1 hour before").tag(60)
                }

                Toggle("Overdue Escalation", isOn: $appState.overdueEscalationEnabled)

                HStack {
                    Text("Pending Notifications")
                    Spacer()
                    Text("\(pendingNotificationCount) / 64")
                        .foregroundStyle(pendingNotificationCount > 50 ? .red : .secondary)
                }
            } header: {
                Text("Notifications")
            } footer: {
                if appState.overdueEscalationEnabled {
                    Text("Overdue tasks will remind you daily at 9:00 AM until completed (max 7 days).")
                }
            }

            // Permissions
            Section("Permissions") {
                HStack {
                    Label("Microphone", systemImage: "mic.fill")
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }

                HStack {
                    Label("Speech Recognition", systemImage: "waveform")
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }

                HStack {
                    Label("Notifications", systemImage: "bell.fill")
                    Spacer()
                    Image(systemName: notificationManager.isAuthorized ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(notificationManager.isAuthorized ? .green : .red)
                }

                Button("Open System Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }

            // Privacy
            Section {
                HStack {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Privacy First")
                            .font(.subheadline.bold())
                        Text("All voice processing happens on-device. Your audio and transcripts never leave your iPhone.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Privacy")
            }

            // About
            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.0.0 (MVP)")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("Data")
                    Spacer()
                    Text("iCloud Sync Enabled")
                        .foregroundStyle(.secondary)
                }
            }

            // Debug
            #if DEBUG
            Section("Debug") {
                Button("Reset Onboarding") {
                    appState.hasCompletedOnboarding = false
                }
                Button("Clear All Notifications") {
                    UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
                }
            }
            #endif
        }
        .navigationTitle("Settings")
        .onAppear {
            notificationManager.getPendingCount { count in
                pendingNotificationCount = count
            }
        }
    }

    private func formatHour(_ hour: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())!
        return formatter.string(from: date)
    }
}
