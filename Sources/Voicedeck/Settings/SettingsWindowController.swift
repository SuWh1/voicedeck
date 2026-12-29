import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private let window: NSWindow

    init(dictation: Dictation) {
        window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(dictation: dictation)))
        window.title = "Voicedeck Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
