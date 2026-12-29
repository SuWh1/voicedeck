import Foundation

enum AppEnvironment {
    static let modelsFolder = URL.applicationSupportDirectory.appending(path: "Voicedeck")

    // make e2e uses these to test without your microphone, settings or front app.
    #if DEBUG
    private static let variables = ProcessInfo.processInfo.environment
    static let testAudio = variables["VOICEDECK_TEST_AUDIO"].map { URL(filePath: $0) }
    static let testPasteTarget = variables["VOICEDECK_TEST_PASTE_PID"].flatMap { pid_t($0) }
    nonisolated(unsafe) static let defaults = variables["VOICEDECK_TEST_DEFAULTS"].flatMap { UserDefaults(suiteName: $0) } ?? .standard
    static let staysInBackground = variables["VOICEDECK_TEST_DEFAULTS"] != nil
    static let historyFile = variables["VOICEDECK_TEST_HISTORY"].map { URL(filePath: $0) } ?? modelsFolder.appending(path: "history.json")
    #else
    static let testAudio: URL? = nil
    static let testPasteTarget: pid_t? = nil
    nonisolated(unsafe) static let defaults = UserDefaults.standard
    static let staysInBackground = false
    static let historyFile = modelsFolder.appending(path: "history.json")
    #endif
}
