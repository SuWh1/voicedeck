import AppKit
import Carbon.HIToolbox
import Testing
import VoicedeckCore
@testable import Voicedeck

@MainActor @Suite struct TalkKeyMonitorTests {
    private func keyEvent(_ key: Int, type: CGEventType, flags: UInt64 = 0, from process: Int64 = 0) throws -> NSEvent {
        let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key), keyDown: true))
        event.type = type
        event.flags = CGEventFlags(rawValue: flags)
        event.setIntegerValueField(.eventSourceUnixProcessID, value: process)
        return try #require(NSEvent(cgEvent: event))
    }

    @Test func shouldReadRightCommandAsTheTalkKey() throws {
        let down = try keyEvent(kVK_RightCommand, type: .flagsChanged, flags: CGEventFlags.maskCommand.rawValue | 0x10)
        #expect(TalkKeyMonitor.input(for: down, talkKey: .rightCommand) == .talkKeyDown)
        #expect(TalkKeyMonitor.input(for: try keyEvent(kVK_RightCommand, type: .flagsChanged), talkKey: .rightCommand) == .talkKeyUp)
    }

    @Test func shouldTreatLeftCommandAndLettersAsOtherKeys() throws {
        let left = try keyEvent(kVK_Command, type: .flagsChanged, flags: CGEventFlags.maskCommand.rawValue | 0x8)
        #expect(TalkKeyMonitor.input(for: left, talkKey: .rightCommand) == .otherInput)
        #expect(TalkKeyMonitor.input(for: try keyEvent(kVK_ANSI_C, type: .keyDown), talkKey: .rightCommand) == .otherInput)
    }

    @Test func shouldIgnoreItsOwnPasteKeystroke() throws {
        #expect(TalkKeyMonitor.input(for: try keyEvent(kVK_ANSI_V, type: .keyDown, from: Int64(getpid())), talkKey: .rightCommand) == nil)
    }

    @Test func shouldFollowTheChosenTalkKey() throws {
        let option = try keyEvent(kVK_RightOption, type: .flagsChanged, flags: CGEventFlags.maskAlternate.rawValue | 0x40)
        #expect(TalkKeyMonitor.input(for: option, talkKey: .rightOption) == .talkKeyDown)
        #expect(TalkKeyMonitor.input(for: option, talkKey: .rightCommand) == .otherInput)
        let globe = try keyEvent(kVK_Function, type: .flagsChanged, flags: CGEventFlags.maskSecondaryFn.rawValue)
        #expect(TalkKeyMonitor.input(for: globe, talkKey: .globe) == .talkKeyDown)
    }

    @Test func shouldDiscardWithEscape() throws {
        #expect(TalkKeyMonitor.input(for: try keyEvent(kVK_Escape, type: .keyDown), talkKey: .rightCommand) == .discard)
    }

    @Test func shouldKnowWhichSideOfTheKeyboardIsHeld() {
        let rightCommand = CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x10)
        let leftCommand = CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x8)
        #expect(TalkKeyMonitor.isHeld(.rightCommand, flags: rightCommand))
        #expect(!TalkKeyMonitor.isHeld(.rightCommand, flags: leftCommand))
        #expect(!TalkKeyMonitor.isHeld(.rightCommand, flags: []))
    }
}
