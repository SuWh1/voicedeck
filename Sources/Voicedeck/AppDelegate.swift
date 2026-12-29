import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let dictation = Dictation(settings: SettingsStore())
    private lazy var settingsWindow = SettingsWindowController(dictation: dictation)
    private var pill: PillController?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        let openSettings = { [weak self] in _ = self?.settingsWindow.show() }
        pill = PillController(dictation: dictation, openSettings: openSettings)
        statusItem = StatusItemController(dictation: dictation, openSettings: openSettings)
        Task { await dictation.run() }
        if !dictation.isSetUp { settingsWindow.show() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindow.show()
        return false
    }

    // Whisper's GPU cleanup aborts in exit handlers, so skip them.
    func applicationWillTerminate(_ notification: Notification) {
        _exit(0)
    }
}
