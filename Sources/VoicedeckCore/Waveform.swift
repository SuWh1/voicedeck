import Foundation

public enum Waveform {
    public static let barCount = 10
    static let shortest = 2.0
    static let tallest = 18.0
    private static let quietDecibels: Float = -52
    private static let loudDecibels: Float = -16

    public static func level(of samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        let power = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)
        let decibels = 10 * log10(max(power, .leastNormalMagnitude))
        return min(max((decibels - quietDecibels) / (loudDecibels - quietDecibels), 0), 1)
    }

    public static func height(bar: Int, level: Float, time: Double) -> Double {
        let center = Double(barCount - 1) / 2
        let bulge = 1 - 0.55 * pow(abs(Double(bar) - center) / center, 2)
        let ripple = 0.5 + 0.5 * sin(time * 9 - Double(bar) * 1.3)
        let voice = Double(min(max(level, 0), 1))
        let resting = shortest + 1.5 * ripple * bulge
        return min(resting + voice * bulge * (tallest - shortest) * (0.45 + 0.55 * ripple), tallest)
    }
}
