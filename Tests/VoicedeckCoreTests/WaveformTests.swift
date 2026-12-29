import Testing
@testable import VoicedeckCore

@Suite struct WaveformTests {
    private func heights(level: Float, time: Double = 0.3) -> [Double] {
        (0..<Waveform.barCount).map { Waveform.height(bar: $0, level: level, time: time) }
    }

    @Test func shouldStayInsideThePill() {
        for time in stride(from: 0, to: 3, by: 0.05) {
            #expect(heights(level: 1, time: time).allSatisfy { (2...18).contains($0) })
            #expect(heights(level: 0, time: time).allSatisfy { (2...4).contains($0) })
        }
    }

    @Test func shouldGrowWithTheVoiceAndBeTallestInTheMiddle() {
        #expect(heights(level: 0.8).reduce(0, +) > heights(level: 0.2).reduce(0, +))
        let average = (0..<Waveform.barCount).map { bar in
            stride(from: 0, to: 4, by: 0.05).map { Waveform.height(bar: bar, level: 0.6, time: $0) }.reduce(0, +)
        }
        #expect(average[4] > average[0])
        #expect(average[5] > average[9])
    }

    @Test func shouldMapQuietAndLoudSoundToZeroAndOne() {
        #expect(Waveform.level(of: []) == 0)
        #expect(Waveform.level(of: [Float](repeating: 0.0001, count: 100)) == 0)
        #expect(Waveform.level(of: [Float](repeating: 0.5, count: 100)) == 1)
        #expect((0.2...0.9).contains(Waveform.level(of: [Float](repeating: 0.02, count: 100))))
    }
}
