import AVFoundation
import VoicedeckCore

enum AudioError: LocalizedError {
    case noMicrophone, unsupportedFormat

    var errorDescription: String? {
        switch self {
        case .noMicrophone: "No microphone was found."
        case .unsupportedFormat: "This audio format is not supported."
        }
    }
}

final class Resampler {
    private let converter: AVAudioConverter
    private let output: AVAudioFormat

    init(from input: AVAudioFormat) throws {
        guard let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Audio.sampleRate, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: input, to: output) else { throw AudioError.unsupportedFormat }
        self.output = output
        self.converter = converter
    }

    func convert(_ buffer: AVAudioPCMBuffer) throws -> [Float] {
        let ratio = output.sampleRate / buffer.format.sampleRate
        guard let result = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024) else {
            throw AudioError.unsupportedFormat
        }
        nonisolated(unsafe) var pending: AVAudioPCMBuffer? = buffer
        var error: NSError?
        converter.convert(to: result, error: &error) { _, status in
            defer { pending = nil }
            status.pointee = pending == nil ? .noDataNow : .haveData
            return pending
        }
        if let error { throw error }
        return Array(UnsafeBufferPointer(start: result.floatChannelData?[0], count: Int(result.frameLength)))
    }
}

enum AudioFile {
    static func samples(at url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else {
            throw AudioError.unsupportedFormat
        }
        try file.read(into: buffer)
        return try Resampler(from: file.processingFormat).convert(buffer)
    }
}
