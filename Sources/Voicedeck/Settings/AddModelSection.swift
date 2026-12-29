import SwiftUI
import UniformTypeIdentifiers
import VoicedeckCore

struct AddModelSection: View {
    let models: ModelStore
    @State private var link = ""
    @State private var found: [SpeechModel] = []
    @State private var problem: String?
    @State private var isBusy = false
    @State private var choosesFile = false

    var body: some View {
        Section {
            HStack {
                TextField("Hugging Face link", text: $link, prompt: Text("Paste a Hugging Face link"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { run { try await find() } }
                Button("Add") { run { try await find() } }
                    .disabled(isBusy || link.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            ForEach(found) { model in
                LabeledContent(model.name) {
                    Text(model.size)
                    Button("Download") { choose(model) }.accessibilityLabel("Download \(model.name)")
                }
            }
            HStack {
                Button("Choose File…") { choosesFile = true }.disabled(isBusy)
                Text("or drop a .bin file here").foregroundStyle(.secondary)
                Spacer()
                if isBusy { ProgressView().controlSize(.small).accessibilityLabel("Checking the model") }
            }
            if let problem { Text(problem).font(.callout).foregroundStyle(.orange) }
        } header: {
            Text("Add your own")
        } footer: {
            Text("Any Whisper or Parakeet model made for whisper.cpp works. [Find one on Hugging Face](https://huggingface.co/models?search=whisper+ggml)")
        }
        .dropDestination(for: URL.self) { files, _ in
            guard let file = files.first(where: \.isFileURL) else { return false }
            run { try await models.add(file: file) }
            return true
        }
        .fileImporter(isPresented: $choosesFile, allowedContentTypes: [.data]) { result in
            run { try await models.add(file: try result.get()) }
        }
    }

    private func find() async throws {
        let results = try await models.find(link)
        if results.count == 1 { choose(results[0]) } else { found = results }
    }

    private func choose(_ model: SpeechModel) {
        models.download(model)
        found = []
        link = ""
    }

    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        guard !isBusy else { return }
        isBusy = true
        problem = nil
        found = []
        Task {
            do { try await action() } catch { problem = error.localizedDescription }
            isBusy = false
        }
    }
}
