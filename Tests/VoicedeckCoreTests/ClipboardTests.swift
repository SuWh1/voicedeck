import AppKit
import Testing
@testable import VoicedeckCore

@MainActor @Suite struct ClipboardTests {
    private func withPasteboard(_ body: (NSPasteboard) -> Void) {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        body(pasteboard)
    }

    @Test func shouldBringBackWhatWasCopiedBefore() {
        withPasteboard { board in
            board.clearContents()
            board.setString("old", forType: .string)
            board.setData(Data([1, 2]), forType: .rtf)
            let loan = ClipboardLoan(text: "dictated", on: board)
            #expect(board.string(forType: .string) == "dictated")
            loan.giveBack()
            #expect(board.string(forType: .string) == "old")
            #expect(board.data(forType: .rtf) == Data([1, 2]))
        }
    }

    @Test func shouldNotOverwriteSomethingCopiedMeanwhile() {
        withPasteboard { board in
            board.clearContents()
            board.setString("old", forType: .string)
            let loan = ClipboardLoan(text: "dictated", on: board)
            board.clearContents()
            board.setString("newer", forType: .string)
            loan.giveBack()
            #expect(board.string(forType: .string) == "newer")
        }
    }

    @Test func shouldHideTheDictationFromClipboardManagers() {
        withPasteboard { board in
            _ = ClipboardLoan(text: "dictated", on: board)
            #expect(board.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.TransientType")) == true)
        }
    }

    @Test func shouldLeaveAnEmptyClipboardEmpty() {
        withPasteboard { board in
            board.clearContents()
            ClipboardLoan(text: "dictated", on: board).giveBack()
            #expect(board.string(forType: .string) == nil)
        }
    }

    @Test func shouldNotPutACopiedPasswordBack() {
        withPasteboard { board in
            board.clearContents()
            board.setString("secret", forType: .string)
            board.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
            ClipboardLoan(text: "dictated", on: board).giveBack()
            #expect(board.string(forType: .string) == nil)
        }
    }
}
