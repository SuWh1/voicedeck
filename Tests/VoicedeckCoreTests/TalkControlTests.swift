import Testing
@testable import VoicedeckCore

@Suite struct TalkControlTests {
    private func run(_ steps: [(TalkControl.Input, Double)]) -> [TalkControl.Action] {
        steps.reduce((TalkControl(), [TalkControl.Action]())) { result, step in
            let (next, action) = result.0.handling(step.0, at: step.1)
            return (next, result.1 + [action])
        }.1
    }

    @Test func shouldRecordWhileTheTalkKeyIsHeld() {
        #expect(run([(.talkKeyDown, 0), (.talkKeyUp, 2)]) == [.start, .finish])
    }

    @Test func shouldCancelAnAccidentalTap() {
        #expect(run([(.talkKeyDown, 0), (.talkKeyUp, 0.1)]) == [.start, .cancel])
    }

    @Test func shouldCancelWhenTheTalkKeyIsPartOfAShortcut() {
        #expect(run([(.talkKeyDown, 0), (.otherInput, 1), (.talkKeyUp, 2)]) == [.start, .cancel, .none])
    }

    @Test func shouldIgnoreTypingAndStrayReleasesWhenIdle() {
        #expect(run([(.otherInput, 0), (.talkKeyUp, 1), (.stop, 2), (.discard, 3)]) == [.none, .none, .none, .none])
    }

    @Test func shouldIgnoreARepeatedPressWhileRecording() {
        #expect(run([(.talkKeyDown, 0), (.talkKeyDown, 1), (.talkKeyUp, 2)]) == [.start, .none, .finish])
    }

    @Test func shouldKeepRecordingHandsFreeWhileTheUserTypes() {
        #expect(run([(.startHandsFree, 0), (.otherInput, 1), (.stop, 9)]) == [.start, .none, .finish])
    }

    @Test func shouldFinishHandsFreeWithTheTalkKey() {
        #expect(run([(.startHandsFree, 0), (.talkKeyDown, 5), (.talkKeyUp, 5.1)]) == [.start, .finish, .none])
    }

    @Test func shouldDiscardARecording() {
        #expect(run([(.startHandsFree, 0), (.discard, 3)]) == [.start, .cancel])
        #expect(run([(.talkKeyDown, 0), (.discard, 3), (.talkKeyUp, 4)]) == [.start, .cancel, .none])
    }

    @Test func shouldGoHandsFreeOnADoubleTap() {
        #expect(run([(.talkKeyDown, 0), (.talkKeyUp, 0.1), (.talkKeyDown, 0.3), (.talkKeyUp, 0.4), (.stop, 9)])
            == [.start, .cancel, .start, .none, .finish])
    }

    @Test func shouldNotCountTwoSlowTapsAsADoubleTap() {
        #expect(run([(.talkKeyDown, 0), (.talkKeyUp, 0.1), (.talkKeyDown, 2), (.talkKeyUp, 2.1)])
            == [.start, .cancel, .start, .cancel])
    }

    @Test func shouldReportHandsFreeMode() {
        #expect(TalkControl().handling(.startHandsFree, at: 0).0.isHandsFree)
        #expect(!TalkControl().handling(.talkKeyDown, at: 0).0.isHandsFree)
    }
}
