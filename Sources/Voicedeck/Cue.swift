import AppKit

enum Cue: String {
    case start = "Pop"
    case stop = "Tink"

    private static let volume: Float = 0.25

    @MainActor func play() {
        guard let sound = NSSound(named: rawValue) else { return }
        sound.stop()
        sound.volume = Self.volume
        sound.play()
    }
}
