public enum Audio {
    public static let sampleRate = 16_000.0
    // Whisper returns nothing for clips shorter than one second.
    static let minimumSamples = 17_600

    public static func padded(_ samples: [Float]) -> [Float] {
        samples + [Float](repeating: 0, count: max(0, minimumSamples - samples.count))
    }

    // 768 frames is a 15-second window, 0 is the full 30; on 24 real Russian clips the short one made more mistakes.
    public static func whisperWindow(sampleCount: Int, language: String) -> Int32 {
        language == "en" && Double(sampleCount) <= 14 * sampleRate ? 768 : 0
    }
}
