import AppKit
import AVFoundation
import Observation

@MainActor @Observable
final class Permissions {
    private(set) var microphone = false
    private(set) var accessibility = false

    init() {
        refresh()
    }

    func refresh() {
        let microphone = AppEnvironment.testAudio != nil || AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        let accessibility = AXIsProcessTrusted()
        if microphone != self.microphone { self.microphone = microphone }
        if accessibility != self.accessibility { self.accessibility = accessibility }
    }

    func requestMicrophone() async {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .audio)
            refresh()
        } else {
            openSettings(page: "Privacy_Microphone")
        }
    }

    func requestAccessibility() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        openSettings(page: "Privacy_Accessibility")
    }

    private func openSettings(page: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(page)") else { return }
        NSWorkspace.shared.open(url)
    }
}
