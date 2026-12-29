import Foundation

enum WaveFile {
    static func data(_ samples: [Float]) -> Data {
        let rate = UInt32(Audio.sampleRate)
        let audio = samples.reduce(into: Data(capacity: samples.count * 2)) { data, sample in
            data.append(Int16(max(-1, min(1, sample)) * Float(Int16.max)))
        }
        var file = Data("RIFF".utf8)
        file.append(UInt32(36 + audio.count))
        file.append(Data("WAVEfmt ".utf8))
        file.append(UInt32(16))
        file.append(UInt16(1))
        file.append(UInt16(1))
        file.append(rate)
        file.append(rate * 2)
        file.append(UInt16(2))
        file.append(UInt16(16))
        file.append(Data("data".utf8))
        file.append(UInt32(audio.count))
        return file + audio
    }
}

private extension Data {
    mutating func append(_ value: some FixedWidthInteger) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
