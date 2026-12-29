import Testing
@testable import VoicedeckCore

@Suite struct AudioTests {
    @Test func shouldPadShortClipsAndLeaveLongOnesAlone() {
        #expect(Audio.padded([1, 1]).count == Audio.minimumSamples)
        #expect(Audio.padded([1, 1]).prefix(3) == [1, 1, 0])
        #expect(Audio.padded([Float](repeating: 1, count: 50_000)).count == 50_000)
    }

    @Test func shouldUseTheFastWindowOnlyForShortEnglishClips() {
        #expect(Audio.whisperWindow(sampleCount: 14 * 16_000, language: "en") == 768)
        #expect(Audio.whisperWindow(sampleCount: 15 * 16_000, language: "en") == 0)
        #expect(Audio.whisperWindow(sampleCount: 5 * 16_000, language: "ru") == 0)
    }
}
