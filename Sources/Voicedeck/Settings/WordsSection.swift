import SwiftUI
import VoicedeckCore

struct WordsSection: View {
    @Binding var words: [Replacement]

    var body: some View {
        Section {
            ForEach($words) { $word in
                HStack {
                    TextField("When it writes", text: $word.heard, prompt: Text("cloud design"))
                    Image(systemName: "arrow.right").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Write this instead", text: $word.written, prompt: Text("Claude design"))
                    Button("Remove", systemImage: "minus.circle") { words.removeAll { $0.id == word.id } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
            }
            Button("Add Word") { words.append(Replacement(heard: "", written: "")) }
        } header: {
            Text("Your words")
        } footer: {
            Text("Fix names it keeps getting wrong. Left is what Voicedeck writes, right is what you want.")
        }
    }
}
