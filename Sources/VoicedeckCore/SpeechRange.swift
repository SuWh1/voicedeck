public enum SpeechRange {
    public static let samplesPerFrame = 512
    static let marginFrames = 12
    private static let likelySpeech: Float = 0.5
    // The shortest of 100 real dictations had 10 such frames, about a third of a second.
    private static let fewestFrames = 5

    public static func find(in probabilities: [Float], sampleCount: Int) -> Range<Int>? {
        let spoken = probabilities.indices.filter { probabilities[$0] > likelySpeech }
        guard spoken.count >= fewestFrames, let first = spoken.first, let last = spoken.last else { return nil }
        let start = max(first - marginFrames, 0) * samplesPerFrame
        let end = min((last + 1 + marginFrames) * samplesPerFrame, sampleCount)
        return start < end ? start..<end : nil
    }
}
