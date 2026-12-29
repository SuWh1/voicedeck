import AppKit
import Observation
import VoicedeckCore

@MainActor @Observable
final class Dictation {
    enum Phase: String { case setup, loading, ready, recording, transcribing }

    private static let noticeDuration: Duration = .seconds(4)
    private static let refreshInterval: Duration = .seconds(1)

    private(set) var phase = Phase.setup {
        didSet { if phase != oldValue { Log.app.notice("Phase: \(self.phase.rawValue, privacy: .public)") } }
    }
    private(set) var notice: String?
    private(set) var lastText: String?
    private(set) var history = DictationHistory.load(from: AppEnvironment.historyFile)
    private(set) var isHandsFree = false

    let permissions = Permissions()
    let models = ModelStore()
    let settings: SettingsStore

    @ObservationIgnored private let keyMonitor = TalkKeyMonitor()
    @ObservationIgnored private var monitoredKey: TalkKey?
    @ObservationIgnored private var control = TalkControl()
    @ObservationIgnored private var sound: SoundSource?
    @ObservationIgnored private var transcriber: Transcriber?
    @ObservationIgnored private var loaded: SpeechSource?
    @ObservationIgnored private var lastDelivery: Task<Void, Never>?
    @ObservationIgnored private var noticeTimer: Task<Void, Never>?
    @ObservationIgnored private var unfinished = 0

    init(settings: SettingsStore) {
        self.settings = settings
        lastText = history.entries.first?.text
        models.onInstall = { [weak self] in self?.use($0) }
        if let fileName = LoadGuard.unfinished { models.reject(fileName, "Voicedeck closed while it was opening this model.") }
    }

    var level: Float { sound?.level ?? 0 }
    var isSetUp: Bool { permissions.microphone && permissions.accessibility && isModelReady }

    var isModelReady: Bool {
        switch settings.preferences.source {
        case .server: true
        case .model(let fileName): models.status(of: fileName) == .ready
        }
    }

    func use(_ model: SpeechModel) {
        settings.preferences.model = model.fileName
        settings.preferences.usesServer = false
        loaded = nil
        Task { await loadModelIfChanged() }
    }

    func connect(to server: SpeechServer, key: String) async throws {
        try await ServerEngine(server: server) { key }.check()
        try Keychain.save(key, for: server)
        settings.preferences.server = server
        settings.preferences.usesServer = true
        loaded = nil
        Task { await loadModelIfChanged() }
    }

    func run() async {
        while !Task.isCancelled {
            permissions.refresh()
            await loadModelIfChanged()
            updateKeyMonitor()
            finishIfKeyWasReleasedUnseen()
            try? await Task.sleep(for: Self.refreshInterval)
        }
    }

    func handle(_ input: TalkControl.Input, at time: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard transcriber != nil else { return }
        let (next, action) = control.handling(input, at: time)
        control = next
        isHandsFree = next.isHandsFree
        switch action {
        case .none: break
        case .start: startRecording()
        case .cancel: cancelRecording()
        case .finish: finishRecording()
        }
    }

    private func loadModelIfChanged() async {
        let source = settings.preferences.source
        guard loaded != source, isModelReady, phase == .setup || phase == .ready else { return }
        phase = .loading
        transcriber = nil
        loaded = source
        LoadGuard.begin(source)
        defer { LoadGuard.end() }
        do {
            let transcriber = try await Task.detached { try Transcriber(source) }.value
            try await transcriber.warmUp()
            self.transcriber = transcriber
            phase = .ready
        } catch {
            phase = .setup
            if case .model(let fileName) = source { models.reject(fileName, error.localizedDescription) }
            show(error)
        }
    }

    private func updateKeyMonitor() {
        let wanted = permissions.accessibility ? settings.preferences.talkKey : nil
        guard wanted != monitoredKey else { return }
        monitoredKey = wanted
        if let wanted {
            keyMonitor.start(talkKey: wanted) { [weak self] input, time in self?.handle(input, at: time) }
        } else {
            keyMonitor.stop()
        }
    }

    // macOS hides key events while a password field is focused, which would leave the microphone on.
    private func finishIfKeyWasReleasedUnseen() {
        guard phase == .recording, !isHandsFree, monitoredKey.map({ !TalkKeyMonitor.isHeld($0) }) ?? true else { return }
        handle(.talkKeyUp)
    }

    private func startRecording() {
        guard permissions.microphone else {
            reset()
            return show("Voicedeck needs the microphone. Open its Settings to allow it.")
        }
        do {
            sound = try AppEnvironment.testAudio.map { try FileSound($0) }
                ?? Recording { [weak self] error in self?.interrupt(error) }
            notice = nil
            phase = .recording
            play(.start)
        } catch {
            reset()
            show(error)
        }
    }

    private func cancelRecording() {
        sound?.stop()
        sound = nil
        settle()
    }

    private func interrupt(_ error: Error) {
        reset()
        finishRecording()
        show("The microphone was disconnected. \(error.localizedDescription)")
    }

    private func reset() {
        control = TalkControl()
        isHandsFree = false
    }

    private func finishRecording() {
        guard let transcriber, let sound else { return }
        self.sound = nil
        unfinished += 1
        phase = .transcribing
        play(.stop)
        let preferences = settings.preferences
        let previous = lastDelivery
        lastDelivery = Task {
            var text = ""
            do {
                text = try await transcriber.transcribe(await sound.finish(), languages: preferences.languages)
            } catch {
                show(error)
            }
            await previous?.value
            unfinished -= 1
            settle()
            await deliver(preferences.replacements.applied(to: text))
        }
    }

    private func settle() {
        guard sound == nil else { return }
        phase = unfinished > 0 ? .transcribing : .ready
    }

    private func deliver(_ text: String) async {
        guard !text.isEmpty else { return }
        lastText = text
        keep(history.adding(text, at: .now, limit: settings.preferences.historyLimit))
        guard permissions.accessibility else {
            Paster.copy(text)
            return show("Copied. Press ⌘V to paste.")
        }
        await Paster.paste(text)
    }

    func setHistoryLimit(_ limit: Int) {
        settings.preferences.historyLimit = limit
        keep(history.trimmed(to: limit))
    }

    func clearHistory() {
        lastText = nil
        keep(DictationHistory())
    }

    private func keep(_ history: DictationHistory) {
        self.history = history
        do {
            try history.save(to: AppEnvironment.historyFile)
        } catch {
            show(error)
        }
    }

    private func play(_ cue: Cue) {
        if settings.preferences.playsSounds { cue.play() }
    }

    private func show(_ error: Error) {
        Log.app.error("\(error.localizedDescription, privacy: .private)")
        show(error.localizedDescription)
    }

    private func show(_ message: String) {
        notice = message
        noticeTimer?.cancel()
        noticeTimer = Task {
            try? await Task.sleep(for: Self.noticeDuration)
            if !Task.isCancelled { notice = nil }
        }
    }
}
