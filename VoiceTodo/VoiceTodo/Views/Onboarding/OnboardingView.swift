import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var voiceManager: VoiceManager
    @EnvironmentObject var notificationManager: NotificationManager
    @State private var currentPage = 0

    var body: some View {
        VStack {
            TabView(selection: $currentPage) {
                // Page 1: Welcome
                OnboardingPage(
                    icon: "checklist",
                    iconColor: .blue,
                    title: "Welcome to VoiceTodo",
                    subtitle: "Create and manage tasks with your voice. Just speak naturally.",
                    examples: [
                        "\"Add buy groceries for tomorrow\"",
                        "\"Mark report done\"",
                        "\"Show overdue tasks\""
                    ]
                )
                .tag(0)

                // Page 2: Voice
                OnboardingPage(
                    icon: "mic.circle.fill",
                    iconColor: .indigo,
                    title: "Voice Powered",
                    subtitle: "Tap the microphone button and speak. VoiceTodo understands natural language and confirms before acting.",
                    examples: [
                        "Understands dates, priorities, and lists",
                        "Always confirms before creating",
                        "All processing stays on your device"
                    ]
                )
                .tag(1)

                // Page 3: Notifications
                OnboardingPage(
                    icon: "bell.badge.fill",
                    iconColor: .orange,
                    title: "Smart Reminders",
                    subtitle: "Get reminded at the right time. Snooze or complete tasks right from the notification.",
                    examples: [
                        "\"Remind me at 3pm to call dentist\"",
                        "Mark Done directly from notification",
                        "Snooze by voice or notification action"
                    ]
                )
                .tag(2)

                // Page 4: Permissions
                permissionsPage
                    .tag(3)
            }
            .tabViewStyle(.page)
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            // Bottom buttons
            HStack {
                if currentPage > 0 {
                    Button("Back") {
                        withAnimation { currentPage -= 1 }
                    }
                    .foregroundStyle(.secondary)
                }

                Spacer()

                if currentPage < 3 {
                    Button("Next") {
                        withAnimation { currentPage += 1 }
                    }
                    .fontWeight(.semibold)
                } else {
                    Button("Get Started") {
                        appState.hasCompletedOnboarding = true
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.blue))
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var permissionsPage: some View {
        VStack(spacing: 32) {
            Spacer()

            Image(systemName: "shield.checkered")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text("Permissions")
                .font(.title)
                .fontWeight(.bold)

            Text("VoiceTodo needs a few permissions to work its magic.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            VStack(spacing: 16) {
                PermissionRow(
                    icon: "mic.fill",
                    title: "Microphone",
                    description: "To hear your voice commands",
                    action: { voiceManager.requestPermissions() }
                )

                PermissionRow(
                    icon: "bell.fill",
                    title: "Notifications",
                    description: "To send task reminders",
                    action: { notificationManager.requestPermission() }
                )
            }
            .padding(.horizontal)

            Spacer()
        }
    }
}

struct OnboardingPage: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let examples: [String]

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: icon)
                .font(.system(size: 72))
                .foregroundStyle(iconColor)

            Text(title)
                .font(.title)
                .fontWeight(.bold)

            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(examples, id: \.self) { example in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.subheadline)
                        Text(example)
                            .font(.subheadline)
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 8)

            Spacer()
            Spacer()
        }
    }
}

struct PermissionRow: View {
    let icon: String
    let title: String
    let description: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(.blue)
                    .frame(width: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("Allow")
                    .font(.subheadline.bold())
                    .foregroundStyle(.blue)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
        }
        .buttonStyle(.plain)
    }
}
