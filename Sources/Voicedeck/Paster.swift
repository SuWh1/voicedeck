import AppKit
import Carbon.HIToolbox
import VoicedeckCore

@MainActor
enum Paster {
    private static let beforePaste: Duration = .milliseconds(50)
    // Slow apps read the clipboard well after ⌘V arrives.
    private static let beforeRestore: Duration = .milliseconds(700)

    static func paste(_ text: String) async {
        let loan = ClipboardLoan(text: text, on: .general)
        try? await Task.sleep(for: beforePaste)
        postCommandV()
        try? await Task.sleep(for: beforeRestore)
        loan.giveBack()
    }

    static func copy(_ text: String) {
        NSPasteboard.general.prepareForNewContents(with: .currentHostOnly)
        NSPasteboard.general.setString(text, forType: .string)
    }

    private static func postCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown)
            event?.flags = .maskCommand
            if let target = AppEnvironment.testPasteTarget {
                event?.postToPid(target)
            } else {
                event?.post(tap: .cghidEventTap)
            }
        }
    }
}
