import AppKit
import Observation

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let dictation: Dictation
    private let openSettingsWindow: () -> Void

    init(dictation: Dictation, openSettings: @escaping () -> Void) {
        self.dictation = dictation
        openSettingsWindow = openSettings
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        updateIcon()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: statusText, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let copy = menu.addItem(withTitle: "Copy Last Dictation", action: dictation.lastText == nil ? nil : #selector(copyLast), keyEquivalent: "")
        copy.target = self
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Voicedeck", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private var statusText: String {
        guard dictation.isSetUp else { return "Setup is not finished" }
        return switch dictation.phase {
        case .setup, .loading: "Loading the speech model…"
        case .ready: "Hold \(dictation.settings.preferences.talkKey.name) and talk"
        case .recording: "Listening…"
        case .transcribing: "Writing…"
        }
    }

    private func updateIcon() {
        let isRecording = withObservationTracking { dictation.phase == .recording } onChange: { [weak self] in
            Task { @MainActor in self?.updateIcon() }
        }
        item.button?.image = NSImage(systemSymbolName: isRecording ? "waveform.circle.fill" : "waveform", accessibilityDescription: "Voicedeck")
    }

    @objc private func copyLast() {
        dictation.lastText.map(Paster.copy)
    }

    @objc private func openSettings() {
        openSettingsWindow()
    }
}
