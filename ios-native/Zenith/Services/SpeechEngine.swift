import AVFoundation
import Foundation
import Speech

/// On-device speech-to-text. TinyASR can replace `AppleSpeechEngine` later
/// without touching the UI — see `ios-native/docs/SPEECH.md`.
protocol SpeechEngine: AnyObject {
    var isAvailable: Bool { get }
    func requestAuthorization() async -> Bool
    func transcribeFile(url: URL, locale: Locale) async throws -> String
    func startLive(locale: Locale, onPartial: @escaping (String) -> Void) async throws
    func stopLive() async -> String
}

enum SpeechEngineError: LocalizedError {
    case notAuthorized
    case recognizerUnavailable
    case onDeviceUnavailable
    case noSpeech
    case engineBusy

    var errorDescription: String? {
        switch self {
        case .notAuthorized: return "Microphone or speech recognition permission is off."
        case .recognizerUnavailable: return "On-device speech isn’t available for this language on this device."
        case .onDeviceUnavailable: return "Apple could not start on-device recognition. Try a sample clip, or type."
        case .noSpeech: return "Didn’t catch that. Try again or type it."
        case .engineBusy: return "Already listening."
        }
    }
}

/// Apple Speech framework, forced on-device (`requiresOnDeviceRecognition`).
/// Locales: en-IN and hi-IN. Audio never leaves the device.
final class AppleSpeechEngine: NSObject, SpeechEngine {
    private var recognizer: SFSpeechRecognizer?
    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var finalText = ""
    private var liveContinuation: CheckedContinuation<Void, Error>?

    var isAvailable: Bool {
        SFSpeechRecognizer(locale: Locale(identifier: "en-IN"))?.isAvailable == true
            || SFSpeechRecognizer(locale: Locale(identifier: "hi-IN"))?.isAvailable == true
    }

    func requestAuthorization() async -> Bool {
        let speech: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        let mic: Bool = await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { continuation.resume(returning: $0) }
        }
        return speech == .authorized && mic
    }

    func transcribeFile(url: URL, locale: Locale) async throws -> String {
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            throw SpeechEngineError.recognizerUnavailable
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                if let result, result.isFinal {
                    let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if text.isEmpty {
                        continuation.resume(throwing: SpeechEngineError.noSpeech)
                    } else {
                        continuation.resume(returning: text)
                    }
                }
            }
        }
    }

    func startLive(locale: Locale, onPartial: @escaping (String) -> Void) async throws {
        if audioEngine != nil { throw SpeechEngineError.engineBusy }
        guard let recognizer = SFSpeechRecognizer(locale: locale) else {
            throw SpeechEngineError.recognizerUnavailable
        }
        self.recognizer = recognizer
        if !recognizer.isAvailable {
            throw SpeechEngineError.onDeviceUnavailable
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        request.taskHint = .dictation

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        finalText = ""
        self.request = request
        self.audioEngine = engine

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            if let result {
                let text = result.bestTranscription.formattedString
                self.finalText = text
                onPartial(text)
            }
            if error != nil || result?.isFinal == true {
                self.teardownAudio()
            }
        }

        engine.prepare()
        try engine.start()
    }

    func stopLive() async -> String {
        request?.endAudio()
        audioEngine?.stop()
        teardownAudio()
        let text = finalText.trimmingCharacters(in: .whitespacesAndNewlines)
        finalText = ""
        return text
    }

    private func teardownAudio() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        task?.cancel()
        task = nil
        request = nil
        audioEngine = nil
    }
}

/// Bundled Simulator clips. Tries on-device file transcription first; if Apple
/// has no speech assets in the Simulator, injects the known transcript so the
/// parser still runs on the same path as a real utterance.
struct VoiceClip: Identifiable, Equatable {
    var id: String
    var file: String
    var lang: String
    var label: String
    var expect: String
}

enum VoiceClipLibrary {
    static let clips: [VoiceClip] = [
        VoiceClip(id: "en-diesel-cash", file: "en-diesel-cash", lang: "en", label: "English · diesel cash", expect: "500 rupees diesel, cash"),
        VoiceClip(id: "hi-paanch-sau", file: "hi-paanch-sau", lang: "hi", label: "Hindi · पाँच सौ डीजल", expect: "पाँच सौ का डीजल कैश में"),
        VoiceClip(id: "hinglish-diesel", file: "hinglish-diesel", lang: "hi", label: "Hinglish · paanch sau", expect: "paanch sau ka diesel cash mein")
    ]

    static func url(for clip: VoiceClip) -> URL? {
        Bundle.main.url(forResource: clip.file, withExtension: "wav", subdirectory: "Voice")
            ?? Bundle.main.url(forResource: clip.file, withExtension: "wav")
    }
}
