import AppKit
import Carbon.HIToolbox
import VoicedeckCore

@MainActor
final class TalkKeyMonitor {
    private static let events: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown]
    private var monitors: [Any] = []

    func start(talkKey: TalkKey, onInput: @escaping @MainActor (TalkControl.Input, TimeInterval) -> Void) {
        stop()
        let handle = { (event: NSEvent) in
            guard let input = Self.input(for: event, talkKey: talkKey) else { return }
            MainActor.assumeIsolated { onInput(input, event.timestamp) }
        }
        // Global monitors skip events sent to Voicedeck's own windows.
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: Self.events, handler: handle),
            NSEvent.addLocalMonitorForEvents(matching: Self.events) { event in
                handle(event)
                return event
            },
        ].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    // CGEventSource.keyState always reports modifier keys as released.
    nonisolated static func isHeld(
        _ talkKey: TalkKey, flags: CGEventFlags = CGEventSource.flagsState(.combinedSessionState)
    ) -> Bool {
        flags.rawValue & UInt64(talkKey.flag) != 0
    }

    nonisolated static func input(for event: NSEvent, talkKey: TalkKey) -> TalkControl.Input? {
        guard event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) != Int64(getpid()) else { return nil }
        if event.type == .keyDown, event.keyCode == kVK_Escape { return .discard }
        guard event.type == .flagsChanged, event.keyCode == talkKey.keyCode else { return .otherInput }
        return event.modifierFlags.rawValue & talkKey.flag != 0 ? .talkKeyDown : .talkKeyUp
    }
}

private extension TalkKey {
    var keyCode: Int {
        switch self {
        case .rightCommand: kVK_RightCommand
        case .rightOption: kVK_RightOption
        case .globe: kVK_Function
        }
    }

    // AppKit reports left and right modifiers only through these device-specific bits.
    var flag: UInt {
        switch self {
        case .rightCommand: 0x10
        case .rightOption: 0x40
        case .globe: NSEvent.ModifierFlags.function.rawValue
        }
    }
}
