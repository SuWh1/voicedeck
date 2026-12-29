// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Voicedeck",
    // Whisper is twice as slow on M5 when built for macOS 14: Metal then hides the tensor API.
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "Voicedeck", targets: ["Voicedeck"]),
    ],
    targets: [
        .binaryTarget(
            name: "whisper",
            url: "https://github.com/ggml-org/whisper.cpp/releases/download/v1.9.2/whisper-v1.9.2-xcframework.zip",
            checksum: "af74fed13ea7f2d5ca2a39d9f58ec177713fafd7cab63aef4e27b79f3ceca80b"
        ),
        .target(name: "VoicedeckCore"),
        .executableTarget(name: "Voicedeck", dependencies: ["VoicedeckCore", "whisper"]),
        .testTarget(name: "VoicedeckCoreTests", dependencies: ["VoicedeckCore"]),
        .testTarget(name: "VoicedeckTests", dependencies: ["Voicedeck", "VoicedeckCore"]),
    ]
)
