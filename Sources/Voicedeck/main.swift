import AppKit

if let flag = CommandLine.arguments.firstIndex(of: "--transcribe") {
    let paths = Array(CommandLine.arguments.dropFirst(flag + 1))
    let preferences = SettingsStore().preferences
    Task {
        let status = await TranscribeCommand.run(paths: paths, preferences: preferences)
        fflush(stdout)
        // Whisper's GPU cleanup aborts in exit handlers, so skip them.
        _exit(status)
    }
    dispatchMain()
}

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.setActivationPolicy(.accessory)
application.run()
