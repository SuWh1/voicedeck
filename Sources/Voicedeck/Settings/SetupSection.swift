import SwiftUI
import VoicedeckCore

struct SetupSection: View {
    let dictation: Dictation

    var body: some View {
        Section {
            SetupRow(title: "Speech model", detail: modelDetail, isDone: dictation.model.status == .ready) { modelControl }
            SetupRow(title: "Microphone", detail: "To hear you while you hold the talk key.", isDone: dictation.permissions.microphone) {
                Button("Allow…") { Task { await dictation.permissions.requestMicrophone() } }
            }
            SetupRow(
                title: "Accessibility",
                detail: accessibilityDetail,
                isDone: dictation.permissions.accessibility
            ) {
                Button("Open Settings…") { dictation.permissions.requestAccessibility() }
            }
        } header: {
            Text(dictation.isSetUp ? "Ready to use" : "Set up Voicedeck")
        }
    }

    private var accessibilityDetail: String {
        let purpose = "To notice the talk key and paste the text. Turn on Voicedeck in the list that opens"
        guard #available(macOS 27, *) else { return "\(purpose)." }
        return "\(purpose). macOS calls it Device Control and Data Access."
    }

    private var modelDetail: String {
        switch dictation.model.status {
        case .ready: "Whisper large-v3-turbo. Everything runs on this Mac."
        case .missing: "Whisper large-v3-turbo, a one-time download of 574 MB from Hugging Face."
        case .downloading(let progress): "Downloading… \(progress.formatted(.percent.precision(.fractionLength(0))))"
        case .failed(let reason): reason
        }
    }

    @ViewBuilder private var modelControl: some View {
        switch dictation.model.status {
        case .downloading(let progress):
            ProgressView(value: progress).frame(width: 90).accessibilityLabel("Download progress")
            Button("Cancel") { dictation.model.cancel() }
        case .failed: Button("Try Again") { dictation.model.download() }
        case .missing, .ready: Button("Download") { dictation.model.download() }
        }
    }
}

private struct SetupRow<Control: View>: View {
    let title: String
    let detail: String
    let isDone: Bool
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if isDone {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Done")
            } else {
                control
            }
        }
    }
}
