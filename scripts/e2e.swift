// Presses the real pill, speaks through a test recording and receives the paste itself. Run it with make e2e.
import AppKit

struct Failure: Error, CustomStringConvertible { let description: String }

final class Receiver: NSApplication {
    var pasted: [String] = []

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 9, event.modifierFlags.contains(.command) {
            pasted.append(NSPasteboard.general.string(forType: .string) ?? "")
        } else {
            super.sendEvent(event)
        }
    }
}

struct VoicedeckRun {
    let process = Process()
    private let suite = "voicedeck-e2e-\(UUID().uuidString)"
    let history = FileManager.default.temporaryDirectory.appending(path: "voicedeck-e2e-\(UUID().uuidString).json")

    init(says sentence: String, settings: String) throws {
        let audio = FileManager.default.temporaryDirectory.appending(path: "voicedeck-e2e-\(UUID().uuidString).aiff")
        let speech = Process()
        speech.executableURL = URL(filePath: "/usr/bin/say")
        speech.arguments = ["-v", "Samantha", "-o", audio.path, sentence]
        try speech.run()
        speech.waitUntilExit()
        UserDefaults(suiteName: suite)?.set(Data(settings.utf8), forKey: "preferences")
        process.executableURL = URL(filePath: "dist/Voicedeck.app/Contents/MacOS/Voicedeck")
        process.environment = ProcessInfo.processInfo.environment.merging([
            "VOICEDECK_TEST_AUDIO": audio.path,
            "VOICEDECK_TEST_PASTE_PID": "\(getpid())",
            "VOICEDECK_TEST_DEFAULTS": suite,
            "VOICEDECK_TEST_HISTORY": history.path,
        ]) { $1 }
        try process.run()
    }

    func quit() {
        process.terminate()
        process.waitUntilExit()
        UserDefaults.standard.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: history)
    }

    @MainActor func press(_ label: String) async throws {
        let button = try await waitFor("the \(label) button") { find(label, in: AXUIElementCreateApplication(process.processIdentifier)) }
        AXUIElementPerformAction(button, kAXPressAction as CFString)
    }

    private func find(_ label: String, in element: AXUIElement) -> AXUIElement? {
        if attribute(kAXDescriptionAttribute, of: element) as? String == label { return element }
        let names = [kAXWindowsAttribute, kAXChildrenAttribute]
        return names.lazy.flatMap { attribute($0, of: element) as? [AXUIElement] ?? [] }.compactMap { find(label, in: $0) }.first
    }

    private func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return value
    }
}

@MainActor func waitFor<T>(_ what: String, seconds: Double = 15, _ value: () -> T?) async throws -> T {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        if let value = value() { return value }
        try await Task.sleep(for: .milliseconds(50))
    }
    throw Failure(description: "timed out waiting for \(what)")
}

@MainActor func check(_ name: String, _ passed: Bool, _ detail: String = "") throws {
    guard passed else { throw Failure(description: "\(name) \(detail)") }
    print("ok   \(name)")
}

@MainActor func with(_ run: VoicedeckRun, _ body: (VoicedeckRun) async throws -> Void) async throws {
    defer { run.quit() }
    // The button does nothing until the speech model is loaded.
    try await Task.sleep(for: .seconds(3))
    try await body(run)
}

@MainActor func dictate(_ run: VoicedeckRun, into app: Receiver) async throws -> String {
    let count = app.pasted.count
    try await run.press("Start dictating")
    try await run.press("Finish")
    return try await waitFor("the paste") { app.pasted.count > count ? app.pasted.last : nil }
}

@MainActor func runChecks(_ app: Receiver) async throws {
    let clipboard = "clipboard before the test"
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(clipboard, forType: .string)
    let settings = #"{"languages":["en"],"playsSounds":false,"showsIdlePill":true,"replacements":[{"id":"9F0B4C52-6C0B-4B5C-9E1B-0D7C6B0B7A11","heard":"login page","written":"LoginPage"}]}"#

    try await with(VoicedeckRun(says: "Please fix the login page and push it to the dev branch.", settings: settings)) { run in
        let text = try await dictate(run, into: app)
        try check("speech is pasted as text", text.lowercased().contains("push it to the dev branch"), text)
        try check("your words are applied", text.contains("LoginPage"), text)
        try await Task.sleep(for: .seconds(1))
        try check("the clipboard is given back", NSPasteboard.general.string(forType: .string) == clipboard)
        let again = try await dictate(run, into: app)
        try check("a second dictation works", again == text, again)
        let count = app.pasted.count
        try await run.press("Start dictating")
        try await run.press("Discard")
        try await Task.sleep(for: .seconds(2))
        try check("a discarded dictation pastes nothing", app.pasted.count == count)
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: run.history)) as? [[String: Any]]
        try check("both dictations are in the history", saved?.compactMap { $0["text"] as? String } == [text, text])
        try check("the app is still running", run.process.isRunning)
    }

    try await with(VoicedeckRun(says: "[[slnc 3000]]", settings: settings)) { run in
        let count = app.pasted.count
        try await run.press("Start dictating")
        try await run.press("Finish")
        try await Task.sleep(for: .seconds(2))
        try check("silence pastes nothing", app.pasted.count == count)
    }
}

guard AXIsProcessTrusted() else {
    print("Allow your terminal in System Settings › Privacy & Security › Accessibility first.")
    exit(1)
}
let app = Receiver.shared as! Receiver
app.setActivationPolicy(.accessory)
let clipboardBefore = NSPasteboard.general.string(forType: .string)
Task { @MainActor in
    var status: Int32 = 0
    do {
        try await runChecks(app)
        print("All end-to-end checks passed.")
    } catch {
        print("FAIL \(error)")
        status = 1
    }
    NSPasteboard.general.clearContents()
    clipboardBefore.map { _ = NSPasteboard.general.setString($0, forType: .string) }
    exit(status)
}
app.run()
