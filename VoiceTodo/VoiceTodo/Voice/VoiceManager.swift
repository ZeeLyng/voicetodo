import Foundation
import Speech
import AVFoundation
import Combine

enum VoiceState {
    case idle
    case listening
    case processing
    case error(String)
}

class VoiceManager: ObservableObject {
    @Published var state: VoiceState = .idle
    @Published var transcript: String = ""
    @Published var partialTranscript: String = ""
    @Published var isAuthorized = false

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    // MARK: - Permissions

    func requestPermissions() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                switch status {
                case .authorized:
                    self?.requestMicPermission()
                case .denied, .restricted, .notDetermined:
                    self?.isAuthorized = false
                    self?.state = .error("Speech recognition not authorized. Enable in Settings.")
                @unknown default:
                    self?.isAuthorized = false
                }
            }
        }
    }

    private func requestMicPermission() {
        AVAudioApplication.requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                self?.isAuthorized = granted
                if !granted {
                    self?.state = .error("Microphone access not granted. Enable in Settings.")
                }
            }
        }
    }

    // MARK: - Recording

    func startListening() {
        guard isAuthorized else {
            requestPermissions()
            return
        }

        guard speechRecognizer?.isAvailable == true else {
            state = .error("Speech recognition unavailable")
            return
        }

        // Cancel any ongoing task
        stopListening()

        transcript = ""
        partialTranscript = ""
        state = .listening

        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            state = .error("Audio session error: \(error.localizedDescription)")
            return
        }

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else { return }

        recognitionRequest.shouldReportPartialResults = true
        recognitionRequest.requiresOnDeviceRecognition = true // Privacy: on-device only

        recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }

            if let result = result {
                DispatchQueue.main.async {
                    self.partialTranscript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.transcript = result.bestTranscription.formattedString
                        self.state = .processing
                    }
                }
            }

            if let error = error {
                DispatchQueue.main.async {
                    // Ignore cancellation errors (normal when stopping)
                    if (error as NSError).code != 216 {
                        self.state = .error("Recognition error: \(error.localizedDescription)")
                    }
                }
                self.stopAudioEngine()
            }
        }

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            self.recognitionRequest?.append(buffer)
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            state = .error("Audio engine error: \(error.localizedDescription)")
        }
    }

    func stopListening() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        stopAudioEngine()

        if !transcript.isEmpty || !partialTranscript.isEmpty {
            if transcript.isEmpty {
                transcript = partialTranscript
            }
            DispatchQueue.main.async {
                self.state = .processing
            }
        } else {
            DispatchQueue.main.async {
                self.state = .idle
            }
        }
    }

    func reset() {
        stopListening()
        transcript = ""
        partialTranscript = ""
        state = .idle
    }

    private func stopAudioEngine() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest = nil
        recognitionTask = nil
    }
}
