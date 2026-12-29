import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let setPolicy: (NSApplication.ActivationPolicy) -> Void

    init(dictation: Dictation, setPolicy: @escaping (NSApplication.ActivationPolicy) -> Void = { NSApp.setActivationPolicy($0) }) {
        window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(dictation: dictation)))
        self.setPolicy = setPolicy
        super.init()
        window.title = "Voicedeck Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
    }

    func show() {
        guard !AppEnvironment.staysInBackground else { return window.orderFrontRegardless() }
        windowWillAppear()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillAppear() {
        setPolicy(.regular)
    }

    func windowWillClose(_ notification: Notification) {
        setPolicy(.accessory)
    }
}
