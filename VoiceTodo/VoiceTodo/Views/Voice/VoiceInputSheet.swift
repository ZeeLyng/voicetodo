import SwiftUI

struct VoiceInputSheet: View {
    @EnvironmentObject var voiceManager: VoiceManager
    @EnvironmentObject var taskStore: TaskStore
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) private var dismiss

    @StateObject private var executor: CommandExecutor = CommandExecutor(
        taskStore: TaskStore(context: PersistenceController.shared.container.viewContext),
        notificationManager: NotificationManager()
    )

    @State private var phase: VoicePhase = .ready
    @State private var parsedCommand: ParsedCommand?
    @State private var executionMessage: String?
    @State private var disambiguationTasks: [TaskItemEntity] = []
    @State private var queryResults: [TaskItemEntity] = []
    @State private var queryLabel = ""
    @State private var pulseAnimation = false

    enum VoicePhase {
        case ready
        case listening
        case confirming
        case clarifying(String)
        case disambiguation
        case result
        case queryResult
        case error(String)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                // Phase-dependent content
                switch phase {
                case .ready:
                    readyView
                case .listening:
                    listeningView
                case .confirming:
                    if let cmd = parsedCommand {
                        ConfirmationCard(
                            command: cmd,
                            onConfirm: { executeCommand(cmd) },
                            onEdit: { dismiss() /* open manual edit */ },
                            onCancel: { resetToReady() }
                        )
                    }
                case .clarifying(let question):
                    clarifyingView(question: question)
                case .disambiguation:
                    disambiguationView
                case .result:
                    resultView
                case .queryResult:
                    queryResultView
                case .error(let msg):
                    errorView(msg)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Voice Command")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        voiceManager.reset()
                        dismiss()
                    }
                }
            }
            .onAppear {
                voiceManager.requestPermissions()
            }
            .onChange(of: voiceManager.state) { _, newState in
                handleVoiceStateChange(newState)
            }
        }
    }

    // MARK: - Ready View
    private var readyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "mic.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.blue)
                .symbolEffect(.pulse, options: .repeating, isActive: false)

            Text("Tap to speak")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Try: \"Add buy groceries due tomorrow\"")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                voiceManager.startListening()
                withAnimation { phase = .listening }
            } label: {
                Text("Start Recording")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 14).fill(.blue))
            }
            .padding(.horizontal, 40)
            .accessibilityLabel("Start voice recording")
        }
    }

    // MARK: - Listening View
    private var listeningView: some View {
        VStack(spacing: 20) {
            // Animated mic indicator
            ZStack {
                Circle()
                    .fill(.blue.opacity(0.1))
                    .frame(width: 120, height: 120)
                    .scaleEffect(pulseAnimation ? 1.3 : 1.0)
                    .opacity(pulseAnimation ? 0 : 0.5)

                Circle()
                    .fill(.blue.opacity(0.2))
                    .frame(width: 100, height: 100)

                Image(systemName: "mic.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.blue)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    pulseAnimation = true
                }
            }
            .onDisappear { pulseAnimation = false }

            Text("Listening...")
                .font(.title3)
                .fontWeight(.medium)

            // Live transcript
            if !voiceManager.partialTranscript.isEmpty {
                Text(voiceManager.partialTranscript)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                    .animation(.easeInOut, value: voiceManager.partialTranscript)
            }

            Button {
                voiceManager.stopListening()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 14).fill(.red))
            }
            .padding(.horizontal, 40)
        }
    }

    // MARK: - Clarifying View
    private func clarifyingView(question: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "questionmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text(question)
                .font(.title3)
                .multilineTextAlignment(.center)

            Button {
                voiceManager.startListening()
                phase = .listening
            } label: {
                Label("Answer by voice", systemImage: "mic.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 14).fill(.blue))
            }
            .padding(.horizontal, 40)

            Button("Cancel") { resetToReady() }
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Disambiguation View
    private var disambiguationView: some View {
        VStack(spacing: 16) {
            Text("Which task?")
                .font(.title3)
                .fontWeight(.semibold)

            ForEach(Array(disambiguationTasks.enumerated()), id: \.element.id) { index, task in
                Button {
                    // Re-execute with the specific task
                    if var cmd = parsedCommand {
                        cmd.targetTitle = task.wrappedTitle
                        cmd.needsClarification = false
                        executeCommand(cmd)
                    }
                } label: {
                    HStack {
                        Text("\(index + 1).")
                            .fontWeight(.bold)
                        Text(task.wrappedTitle)
                        Spacer()
                        if let due = task.dueAt {
                            Text(due.shortRelative)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(.systemGray6)))
                }
                .buttonStyle(.plain)
            }

            Button("Cancel") { resetToReady() }
                .foregroundStyle(.secondary)
        }
        .padding()
    }

    // MARK: - Result View
    private var resultView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)

            Text(executionMessage ?? "Done!")
                .font(.title3)
                .multilineTextAlignment(.center)

            Button("Close") {
                voiceManager.reset()
                dismiss()
            }
            .font(.headline)
            .padding(.horizontal, 40)

            Button("Another command") { resetToReady() }
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Query Result View
    private var queryResultView: some View {
        VStack(spacing: 12) {
            Text(queryLabel)
                .font(.title3)
                .fontWeight(.semibold)

            if queryResults.isEmpty {
                Text("No tasks found")
                    .foregroundStyle(.secondary)
            } else {
                List {
                    ForEach(queryResults, id: \.id) { task in
                        TaskRow(task: task)
                    }
                }
                .listStyle(.plain)
                .frame(maxHeight: 300)
            }

            HStack {
                Button("Close") {
                    voiceManager.reset()
                    dismiss()
                }
                Button("Another command") { resetToReady() }
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Error View
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.red)

            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button("Try Again") { resetToReady() }
                .font(.headline)
        }
    }

    // MARK: - Logic

    private func handleVoiceStateChange(_ state: VoiceState) {
        switch state {
        case .processing:
            processTranscript()
        case .error(let msg):
            phase = .error(msg)
        default:
            break
        }
    }

    private func processTranscript() {
        let transcript = voiceManager.transcript
        guard !transcript.isEmpty else {
            phase = .error("I didn't hear anything. Please try again.")
            return
        }

        let parser = CommandParser()
        parser.setListNames(taskStore.lists.map { $0.wrappedName })
        let command = parser.parse(transcript)
        parsedCommand = command

        if command.confidence < 0.4 {
            phase = .error("I didn't understand \"\(transcript)\". Try something like \"Add buy groceries due tomorrow\".")
        } else if command.needsClarification, let question = command.clarifyingQuestion {
            phase = .clarifying(question)
        } else if command.intent == .undo {
            executeCommand(command)
        } else {
            phase = .confirming
        }
    }

    private func executeCommand(_ command: ParsedCommand) {
        let exec = CommandExecutor(taskStore: taskStore, notificationManager: notificationManager)
        let result = exec.execute(command)

        switch result {
        case .success(let msg):
            executionMessage = msg
            let feedback = UINotificationFeedbackGenerator()
            feedback.notificationOccurred(.success)
            phase = .result
            taskStore.refresh()

        case .needsClarification(let question):
            phase = .clarifying(question)

        case .disambiguation(let tasks):
            disambiguationTasks = tasks
            phase = .disambiguation

        case .error(let msg):
            phase = .error(msg)

        case .queryResult(let tasks, let label):
            queryResults = tasks
            queryLabel = label
            phase = .queryResult
        }
    }

    private func resetToReady() {
        voiceManager.reset()
        parsedCommand = nil
        executionMessage = nil
        disambiguationTasks = []
        queryResults = []
        phase = .ready
    }
}
