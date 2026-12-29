import Testing
@testable import VoicedeckCore

@Suite struct SpeechRangeTests {
    private let frame = SpeechRange.samplesPerFrame

    private func probabilities(_ parts: (Float, Int)...) -> [Float] {
        parts.flatMap { [Float](repeating: $0.0, count: $0.1) }
    }

    @Test func shouldFindNothingInSilenceAndNoise() {
        #expect(SpeechRange.find(in: [], sampleCount: 0) == nil)
        #expect(SpeechRange.find(in: probabilities((0.15, 100)), sampleCount: 100 * frame) == nil)
    }

    @Test func shouldIgnoreAClickTooShortToBeAWord() {
        #expect(SpeechRange.find(in: probabilities((0.1, 50), (0.9, 4), (0.1, 50)), sampleCount: 104 * frame) == nil)
    }

    @Test func shouldKeepAShortWord() {
        #expect(SpeechRange.find(in: probabilities((0.1, 5), (0.9, 8), (0.1, 5)), sampleCount: 18 * frame) == 0..<(18 * frame))
    }

    @Test func shouldTrimLongSilenceAroundSpeechButKeepAMargin() {
        let range = SpeechRange.find(in: probabilities((0.1, 100), (0.9, 40), (0.1, 60), (0.9, 40), (0.1, 100)), sampleCount: 340 * frame)
        #expect(range == (100 - SpeechRange.marginFrames) * frame..<(240 + SpeechRange.marginFrames) * frame)
    }

    @Test func shouldNotReadPastTheEndOfTheRecording() {
        #expect(SpeechRange.find(in: probabilities((0.9, 10)), sampleCount: 9 * frame + 7) == 0..<(9 * frame + 7))
    }
}
