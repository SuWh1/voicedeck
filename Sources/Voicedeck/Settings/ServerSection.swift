import SwiftUI
import VoicedeckCore

struct ServerSection: View {
    private struct Service: Hashable {
        let name: String
        let address: String
        let model: String
        let keyPage: URL?

        static let all = [
            Service(name: "My own server", address: "", model: "", keyPage: nil),
            Service(name: "Groq", address: "https://api.groq.com/openai/v1", model: "whisper-large-v3-turbo", keyPage: URL(string: "https://console.groq.com/keys")),
            Service(name: "OpenAI", address: "https://api.openai.com/v1", model: "gpt-transcribe", keyPage: URL(string: "https://platform.openai.com/api-keys")),
        ]
    }

    let dictation: Dictation
    @State private var service = Service.all[0]
    @State private var address = ""
    @State private var model = ""
    @State private var key = ""
    @State private var problem: String?
    @State private var isConnecting = false

    var body: some View {
        Section {
            Picker("Service", selection: $service) {
                ForEach(Service.all, id: \.self) { Text($0.name) }
            }
            .onChange(of: service) { _, new in fill(address: new.address, model: new.model) }
            if service.keyPage == nil {
                TextField("Address", text: Binding(get: { address }, set: { edit(address: $0) }), prompt: Text("localhost:8000"))
            }
            TextField("Model name", text: $model, prompt: Text("The name your server uses"))
            LabeledContent("API key") {
                SecureField("API key", text: $key, prompt: Text(service.keyPage == nil ? "Only if it needs one" : "Paste your key")).labelsHidden()
                if let page = service.keyPage { Link("Get a key", destination: page) }
            }
            HStack {
                if isInUse { Label("In use", systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                if let problem { Text(problem).font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
                Spacer()
                if isConnecting { ProgressView().controlSize(.small).accessibilityLabel("Connecting") }
                Button("Connect") { connect() }.disabled(isConnecting || address.isEmpty)
            }
        } header: {
            Text("Use a server")
        } footer: {
            Text(privacy)
        }
        .onAppear(perform: restore)
    }

    private var server: SpeechServer { SpeechServer(address: address, model: model) }
    private var isInUse: Bool { dictation.settings.preferences.source == .server(server) }

    private var privacy: String {
        if address.isEmpty || server.isOnThisMac {
            return "For any other model: run it in a server that speaks the OpenAI audio API and connect it here."
        }
        let warning = server.isEncrypted ? "" : " The connection is not encrypted, so use it only on a network you trust."
        return "Every recording is sent to \(server.host). The key is kept in your Mac's keychain.\(warning)"
    }

    // A key belongs to one server, so it must not travel to the next address.
    private func edit(address: String) {
        if address != self.address { key = "" }
        self.address = address
    }

    private func fill(address: String, model: String) {
        guard address != self.address else { return }
        (self.address, self.model, key, problem) = (address, model, "", nil)
    }

    private func restore() {
        guard address.isEmpty, let saved = dictation.settings.preferences.server else { return }
        (address, model) = (saved.address, saved.model)
        service = Service.all.first { $0.address == saved.address } ?? Service.all[0]
        key = (try? Keychain.key(for: saved)) ?? ""
    }

    private func connect() {
        isConnecting = true
        problem = nil
        Task {
            do { try await dictation.connect(to: server, key: key) } catch { problem = error.localizedDescription }
            isConnecting = false
        }
    }
}
