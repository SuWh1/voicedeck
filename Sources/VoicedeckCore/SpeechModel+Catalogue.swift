import Foundation

extension SpeechModel {
    public static let standard = whisper(
        "ggml-large-v3-turbo-q5_0.bin", name: "Whisper Large Turbo", detail: "Good for most people. Around 100 languages.",
        byteCount: 574_041_195, sha256: "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2"
    )

    public static let catalogue = [
        standard,
        SpeechModel(
            fileName: "ggml-parakeet-ultra-q8_0.bin", name: "Parakeet Ultra",
            detail: "The fastest. English, Russian and 23 other European languages.",
            byteCount: 668_757_119, sha256: "0ec111f8124874c0ec43fe263ae84043e3ee7b2049fd37539ab55be6e1cf8b7b",
            downloadURL: URL(string: "https://huggingface.co/s1lvrn0/parakeet-ultra-ggml/resolve/6892c8e7e9ce9951403c9e875bcf0b14d423573b/ggml-parakeet-ultra-q8_0.bin")
        ),
        whisper(
            "ggml-small-q5_1.bin", name: "Whisper Small", detail: "Small and quick, with more mistakes. Around 100 languages.",
            byteCount: 190_085_487, sha256: "ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb"
        ),
    ]

    private static func whisper(_ fileName: String, name: String, detail: String, byteCount: Int64, sha256: String) -> SpeechModel {
        SpeechModel(
            fileName: fileName, name: name, detail: detail, byteCount: byteCount, sha256: sha256,
            downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/\(fileName)")
        )
    }
}
