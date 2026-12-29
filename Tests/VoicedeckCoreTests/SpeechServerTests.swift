import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct SpeechServerTests {
    @Test(arguments: [
        ("localhost:8000", "http://localhost:8000/v1/audio/transcriptions"),
        ("http://127.0.0.1:8000/", "http://127.0.0.1:8000/v1/audio/transcriptions"),
        ("192.168.1.20:9000/v1", "http://192.168.1.20:9000/v1/audio/transcriptions"),
        ("http://mac-mini.local:9000", "http://mac-mini.local:9000/v1/audio/transcriptions"),
        ("api.groq.com/openai/v1", "https://api.groq.com/openai/v1/audio/transcriptions"),
        (" https://api.openai.com/v1/audio/transcriptions ", "https://api.openai.com/v1/audio/transcriptions"),
        ("http://[::1]:8000", "http://[::1]:8000/v1/audio/transcriptions"),
    ])
    func shouldUnderstandAnAddress(_ address: String, _ endpoint: String) throws {
        #expect(try SpeechServer(address: address, model: "m").endpoint.absoluteString == endpoint)
    }

    @Test(arguments: ["", "   ", "ftp://a.com", "http://", "https://user:pass@a.com/v1", "not an address"])
    func shouldRejectABrokenAddress(_ address: String) {
        #expect(throws: SpeechServerError.badAddress) { try SpeechServer(address: address, model: "m").endpoint }
    }

    @Test(arguments: ["http://api.example.com/v1", "http://8.8.8.8", "http://172.32.0.1", "http://localhost.evil.com"])
    func shouldNotSendAVoiceOverTheInternetUnencrypted(_ address: String) {
        #expect(throws: SpeechServerError.notEncrypted) { try SpeechServer(address: address, model: "m").endpoint }
    }

    @Test func shouldKnowWhetherTheVoiceLeavesThisMac() {
        #expect(SpeechServer(address: "localhost:8000", model: "m").isOnThisMac)
        #expect(SpeechServer(address: "127.0.0.1:8000", model: "m").isOnThisMac)
        #expect(!SpeechServer(address: "192.168.1.20:9000", model: "m").isOnThisMac)
        #expect(!SpeechServer(address: "https://api.openai.com", model: "m").isOnThisMac)
    }

    @Test func shouldKnowWhetherTheConnectionIsEncrypted() {
        #expect(SpeechServer(address: "https://192.168.1.20", model: "m").isEncrypted)
        #expect(!SpeechServer(address: "192.168.1.20:9000", model: "m").isEncrypted)
    }

    @Test func shouldKeepKeysOfDifferentServersApart() throws {
        let groq = try SpeechServer(address: "https://api.groq.com/openai/v1", model: "a").keyName
        #expect(try groq == SpeechServer(address: "api.groq.com/openai", model: "b").keyName)
        #expect(try groq != SpeechServer(address: "https://api.openai.com", model: "a").keyName)
        #expect(try SpeechServer(address: "localhost:1", model: "a").keyName != SpeechServer(address: "localhost:2", model: "a").keyName)
    }

    private func body(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    @Test func shouldSendTheRecordingAndTheKey() throws {
        let request = try SpeechServer(address: "localhost:8000", model: "gigaam").request(samples: [0, 1, -1], languages: ["ru"], key: "secret")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret")
        #expect(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = body(request)
        #expect(body.contains("name=\"model\"\r\n\r\ngigaam\r\n"))
        #expect(body.contains("name=\"language\"\r\n\r\nru\r\n"))
        #expect(body.contains("filename=\"speech.wav\""))
        #expect(body.contains("RIFF"))
    }

    @Test func shouldLetTheServerPickBetweenSeveralLanguages() throws {
        let request = try SpeechServer(address: "localhost:8000", model: "m").request(samples: [0], languages: ["ru", "en"], key: nil)
        #expect(!body(request).contains("language"))
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func shouldNameEveryLanguageForGPTTranscribe() throws {
        let body = body(try SpeechServer(address: "api.openai.com", model: "gpt-transcribe").request(samples: [0], languages: ["ru", "en"], key: "k"))
        #expect(body.contains("name=\"languages[]\"\r\n\r\nru\r\n"))
        #expect(body.contains("name=\"languages[]\"\r\n\r\nen\r\n"))
        #expect(!body.contains("name=\"language\""))
    }

    @Test func shouldNotLetAModelNameBreakTheRequest() throws {
        let body = body(try SpeechServer(address: "localhost", model: " m\r\n--x\r\n ").request(samples: [0], languages: [], key: nil))
        #expect(body.contains("name=\"model\"\r\n\r\nm--x\r\n"))
    }

    @Test func shouldReadTheText() throws {
        #expect(try SpeechServer.text(from: Data(#"{"text":" Hello there. ","languages":[]}"#.utf8), status: 200) == "Hello there.")
    }

    @Test(arguments: [
        (401, "", "API key"), (403, "", "API key"), (404, "", "address and the model"), (413, "", "too long"), (429, "", "limit"),
        (400, #"{"error":{"message":"Unknown model x"}}"#, "Unknown model x"), (500, "oops", "500"), (200, "<html>", "not a speech server"),
        (302, "", "302"),
    ])
    func shouldExplainWhatWentWrong(_ status: Int, _ body: String, _ expected: String) {
        let error = #expect(throws: SpeechServerError.self) { try SpeechServer.text(from: Data(body.utf8), status: status) }
        #expect(error?.localizedDescription.contains(expected) == true)
    }

    @Test func shouldMakeAWaveFileOfTheRecording() {
        let wave = WaveFile.data([0, 1, -1, 2])
        #expect(wave.count == 44 + 8)
        #expect(String(decoding: wave.prefix(4), as: UTF8.self) == "RIFF")
        #expect(wave.suffix(8).map { $0 } == [0, 0, 0xff, 0x7f, 0x01, 0x80, 0xff, 0x7f])
        #expect(wave[24..<28].map { $0 } == [0x80, 0x3e, 0, 0])
    }
}
