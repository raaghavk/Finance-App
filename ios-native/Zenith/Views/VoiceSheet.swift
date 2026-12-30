import SwiftData
import SwiftUI

struct VoiceSheet: View {
    @Binding var draft: ParsedExpense?
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [AppSettings]

    @State private var engine = AppleSpeechEngine()
    @State private var listening = false
    @State private var partial = ""
    @State private var status = "Hold the mic, or try a sample."
    @State private var errorText: String?
    @State private var localeID = "en-IN"
    @State private var holdStarted = false

    private var locale: Locale { Locale(identifier: localeID) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Picker("Language", selection: $localeID) {
                    Text("English").tag("en-IN")
                    Text("हिंदी").tag("hi-IN")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("voice.locale")

                Spacer()

                Text(partial.isEmpty ? "₹600 dinner, split with 3" : partial)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(partial.isEmpty ? .tertiary : .primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Text(errorText ?? status)
                    .font(.subheadline)
                    .foregroundStyle(errorText == nil ? Color.secondary : Color.red)
                    .multilineTextAlignment(.center)

                Spacer()

                holdMic

                sampleRow

                Button("Type instead") { dismiss() }
                    .font(.subheadline.weight(.semibold))
                    .padding(.bottom, 8)
                    .accessibilityIdentifier("voice.typeInstead")
            }
            .padding(24)
            .navigationTitle("Speak")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                localeID = settings.first?.speechLocaleIdentifier ?? "en-IN"
                _ = await engine.requestAuthorization()
            }
        }
    }

    private var holdMic: some View {
        Image(systemName: listening ? "waveform.circle.fill" : "mic.circle.fill")
            .font(.system(size: 88))
            .foregroundStyle(Color.accentColor)
            .symbolEffect(.variableColor.iterative, isActive: listening)
            .scaleEffect(listening ? 1.08 : 1)
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: listening)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !holdStarted {
                            holdStarted = true
                            Task { await beginLive() }
                        }
                    }
                    .onEnded { _ in
                        holdStarted = false
                        Task { await finishLive() }
                    }
            )
            .onTapGesture {
                Task {
                    if listening { await finishLive() } else { await beginLive() }
                }
            }
            .accessibilityLabel(listening ? "Stop listening" : "Start listening")
            .accessibilityIdentifier("voice.mic")
            .sensoryFeedback(.impact(weight: .medium), trigger: listening)
    }

    private var sampleRow: some View {
        VStack(spacing: 8) {
            Text("Simulator samples")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(VoiceClipLibrary.clips) { clip in
                Button {
                    Task { await runClip(clip) }
                } label: {
                    Label(clip.label, systemImage: "waveform")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("voice.clip.\(clip.id)")
            }
        }
    }

    private func beginLive() async {
        guard !listening else { return }
        errorText = nil
        partial = ""
        status = "Listening…"
        Haptics.medium()
        do {
            listening = true
            try await engine.startLive(locale: locale) { text in
                Task { @MainActor in
                    partial = text
                }
            }
        } catch {
            listening = false
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            status = "Type it, or use a sample clip."
            Haptics.warning()
        }
    }

    private func finishLive() async {
        guard listening else { return }
        let text = await engine.stopLive()
        listening = false
        Haptics.light()
        applyTranscript(text)
    }

    private func runClip(_ clip: VoiceClip) async {
        errorText = nil
        status = "Transcribing \(clip.label)…"
        Haptics.light()
        let clipLocale = Locale(identifier: clip.lang == "en" ? "en-IN" : "hi-IN")
        if let url = VoiceClipLibrary.url(for: clip) {
            do {
                let spoken = try await engine.transcribeFile(url: url, locale: clipLocale)
                applyTranscript(spoken)
                return
            } catch {
                // Simulator often has no on-device speech assets.
                status = "On-device recognizer skipped — using known transcript."
            }
        }
        applyTranscript(clip.expect)
    }

    private func applyTranscript(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorText = SpeechEngineError.noSpeech.errorDescription
            return
        }
        partial = trimmed
        let parsed = ExpenseParser.parseVoiceExpense(trimmed)
        draft = parsed
        Haptics.success()
    }
}
