import SwiftUI
import VoicedeckCore

struct ModelsSheet: View {
    let dictation: Dictation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Models") {
                    ForEach(dictation.models.models) { ModelRow(model: $0, dictation: dictation) }
                }
                AddModelSection(models: dictation.models)
                ServerSection(dictation: dictation)
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(width: 480, height: 600)
    }
}

struct DownloadProgress: View {
    let value: Double
    let cancel: () -> Void

    var body: some View {
        ProgressView(value: value).frame(width: 90).accessibilityLabel("Download progress")
        Button("Cancel", action: cancel)
    }
}

extension SpeechModel {
    var size: String { byteCount.formatted(.byteCount(style: .file)) }
}

private struct ModelRow: View {
    let model: SpeechModel
    let dictation: Dictation
    @State private var problem: String?

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name)
                Text(problem ?? detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            control
        }
        .accessibilityElement(children: .contain)
    }

    private var isInUse: Bool { dictation.settings.preferences.source == .model(model.fileName) }

    private var detail: String {
        if case .failed(let reason) = dictation.models.status(of: model.fileName) { return reason }
        return "\(model.detail.hasSuffix(".") ? model.detail : "\(model.detail).") \(model.size)"
    }

    @ViewBuilder private var control: some View {
        switch dictation.models.status(of: model.fileName) {
        case .ready where isInUse:
            Label("In use", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .ready:
            Button("Use") { dictation.use(model) }.accessibilityLabel("Use \(model.name)")
            removeButton
        case .downloading(let progress): DownloadProgress(value: progress) { dictation.models.cancel(model) }
        case .missing:
            Button("Download") { dictation.models.download(model) }.accessibilityLabel("Download \(model.name)")
        case .failed:
            Button("Try Again") { dictation.models.retry(model) }
            removeButton
        }
    }

    private var removeButton: some View {
        Button("Move \(model.name) to the Trash", systemImage: "trash") { remove() }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("Move to the Trash")
    }

    private func remove() {
        do { try dictation.models.remove(model) } catch { problem = error.localizedDescription }
    }
}
