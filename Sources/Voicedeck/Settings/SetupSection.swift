import SwiftUI
import VoicedeckCore

struct SetupSection: View {
    let dictation: Dictation
    @State private var choosesModel = false

    var body: some View {
        Section {
            SetupRow(title: "Speech model", detail: modelDetail, isDone: dictation.isModelReady) { modelControl }
            Button("Choose Another Model…") { choosesModel = true }
                .sheet(isPresented: $choosesModel) { ModelsSheet(dictation: dictation) }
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

    private var model: SpeechModel {
        dictation.models.models.first { $0.fileName == dictation.settings.preferences.model } ?? .standard
    }

    private var modelDetail: String {
        if case .server(let server) = dictation.settings.preferences.source {
            return "\(server.model.isEmpty ? "The model" : server.model) on \(server.host). \(server.isOnThisMac ? "It runs on this Mac." : "Your voice is sent there.")"
        }
        return switch dictation.models.status(of: model.fileName) {
        case .ready: "\(model.name). Everything runs on this Mac."
        case .missing: "\(model.name), a one-time download of \(model.size) from Hugging Face."
        case .downloading(let progress): "Downloading… \(progress.formatted(.percent.precision(.fractionLength(0))))"
        case .failed(let reason): reason
        }
    }

    @ViewBuilder private var modelControl: some View {
        switch dictation.models.status(of: model.fileName) {
        case .downloading(let progress): DownloadProgress(value: progress) { dictation.models.cancel(model) }
        case .failed: Button("Try Again") { dictation.models.retry(model) }
        case .ready: Button("Use") { dictation.use(model) }
        case .missing: Button("Download") { dictation.models.download(model) }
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
