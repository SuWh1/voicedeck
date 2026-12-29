import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct HuggingFaceTests {
    @Test(arguments: [
        "https://huggingface.co/m2edt/whisper-kk", "huggingface.co/m2edt/whisper-kk/", "m2edt/whisper-kk", "  https://hf.co/m2edt/whisper-kk  ",
        "https://huggingface.co/m2edt/whisper-kk/tree/main", "https://www.huggingface.co/m2edt/whisper-kk?library=transformers#files",
    ])
    func shouldUnderstandAModelPage(_ text: String) throws {
        #expect(try HuggingFaceLink(text) == HuggingFaceLink(repository: "m2edt/whisper-kk", revision: "main", file: nil))
    }

    @Test(arguments: [
        "https://huggingface.co/a/b/blob/main/sub/ggml-x.bin", "https://huggingface.co/a/b/resolve/main/sub/ggml-x.bin?download=true",
    ])
    func shouldUnderstandAFileLink(_ text: String) throws {
        #expect(try HuggingFaceLink(text) == HuggingFaceLink(repository: "a/b", revision: "main", file: "sub/ggml-x.bin"))
    }

    @Test func shouldKeepTheRevisionOfALink() throws {
        #expect(try HuggingFaceLink("https://huggingface.co/a/b/blob/5359861c/ggml-x.bin").revision == "5359861c")
    }

    @Test(arguments: [
        "", "hello", "https://example.com/a/b", "https://huggingface.co/", "https://huggingface.co/only", "https://huggingface.co/datasets/a/b",
        "https://huggingface.co.evil.com/a/b", "../../etc/passwd", "a/b c", "https://huggingface.co/a/..", "https://huggingface.co/spaces/a/b",
    ])
    func shouldRejectOtherText(_ text: String) {
        #expect(throws: HuggingFaceError.self) { try HuggingFaceLink(text) }
    }

    @Test func shouldAskForTheFileList() throws {
        let link = try HuggingFaceLink("a/b")
        #expect(link.fileListURL.absoluteString == "https://huggingface.co/api/models/a/b/tree/main?recursive=true")
    }

    private let listing = Data("""
    [{"type":"directory","path":"sub","size":0},
     {"type":"file","path":"README.md","size":10},
     {"type":"file","path":"pytorch_model.bin","size":900,"lfs":{"oid":"aa","size":900}},
     {"type":"file","path":"sub/ggml-small kk.bin","size":500,"lfs":{"oid":"bb","size":500}},
     {"type":"file","path":"ggml-tiny.bin","size":300,"lfs":{"oid":"cc","size":300}},
     {"type":"file","path":"ggml-turbo.bin","size":574041195,"lfs":{"oid":"\(SpeechModel.standard.sha256 ?? "")","size":574041195}}]
    """.utf8)

    @Test func shouldOfferTheModelsOnThePageSmallestFirst() throws {
        let models = try HuggingFaceLink("a/b").models(in: listing)
        #expect(models.map(\.name) == ["tiny", "sub/small kk", SpeechModel.standard.name])
        #expect(models[1].downloadURL?.absoluteString == "https://huggingface.co/a/b/resolve/main/sub/ggml-small%20kk.bin")
        #expect(models[1].fileName == "a--b--sub--ggml-small kk.bin")
        #expect(models[1].sha256 == "bb")
        #expect(models[1].byteCount == 500)
    }

    @Test func shouldReuseAModelFromTheList() throws {
        #expect(try HuggingFaceLink("a/b").models(in: listing).last == .standard)
    }

    @Test func shouldTakeOnlyTheLinkedFile() throws {
        let link = try HuggingFaceLink("https://huggingface.co/a/b/blob/main/ggml-tiny.bin")
        #expect(try link.models(in: listing).map(\.sha256) == ["cc"])
        let other = try HuggingFaceLink("https://huggingface.co/a/b/blob/main/pytorch_model.bin")
        #expect(try other.models(in: listing).map(\.sha256) == ["aa"])
    }

    @Test func shouldExplainAPageWithoutUsableFiles() throws {
        let page = Data(#"[{"type":"file","path":"pytorch_model.bin","size":900,"lfs":{"oid":"aa","size":900}}]"#.utf8)
        #expect(throws: HuggingFaceError.noModel) { try HuggingFaceLink("a/b").models(in: page) }
        #expect(throws: HuggingFaceError.noModel) { try HuggingFaceLink("https://huggingface.co/a/b/blob/main/gone.bin").models(in: page) }
    }
}
