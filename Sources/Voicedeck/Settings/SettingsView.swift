import SwiftUI
import VoicedeckCore

struct SettingsView: View {
    let dictation: Dictation

    var body: some View {
        @Bindable var settings = dictation.settings
        Form {
            SetupSection(dictation: dictation)
            Section("Talking") {
                Picker("Talk key", selection: $settings.preferences.talkKey) {
                    ForEach(TalkKey.allCases, id: \.self) { Text($0.name) }
                }
                Text("Hold the key, talk, and let go. Double-tap it, or click the pill, to talk hands-free. Esc discards.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Toggle("Show the pill when idle", isOn: $settings.preferences.showsIdlePill)
                Toggle("Play sounds", isOn: $settings.preferences.playsSounds)
                LoginToggle()
            }
            LanguagesSection(languages: $settings.preferences.languages)
            WordsSection(words: $settings.preferences.replacements)
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 620)
    }
}

private struct LoginToggle: View {
    @State private var isEnabled = LoginItem.isEnabled
    @State private var problem: String?

    var body: some View {
        Toggle("Open at login", isOn: Binding(get: { isEnabled }, set: { change(to: $0) }))
        if let problem {
            Text(problem).font(.callout).foregroundStyle(.orange)
        }
    }

    private func change(to enabled: Bool) {
        do {
            try LoginItem.setEnabled(enabled)
            problem = LoginItem.needsApproval ? "Allow Voicedeck in System Settings › General › Login Items." : nil
        } catch {
            problem = error.localizedDescription
        }
        isEnabled = LoginItem.isEnabled
    }
}
