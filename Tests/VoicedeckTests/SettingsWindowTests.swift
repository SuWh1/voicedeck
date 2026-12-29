import AppKit
import Testing
@testable import Voicedeck

@MainActor @Suite struct SettingsWindowTests {
    @Test func shouldBeInTheDockOnlyWhileTheWindowIsOpen() {
        var policies: [NSApplication.ActivationPolicy] = []
        let controller = SettingsWindowController(dictation: Dictation(settings: SettingsStore())) { policies.append($0) }
        #expect(policies.isEmpty)
        controller.windowWillAppear()
        #expect(policies == [.regular])
        controller.windowWillClose(Notification(name: NSWindow.willCloseNotification))
        #expect(policies == [.regular, .accessory])
    }
}
