import SwiftUI

struct LanguagesSection: View {
    @Binding var languages: [String]

    private static let all = WhisperEngine.supportedLanguages
        .map { (code: $0, name: name(of: $0)) }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

    var body: some View {
        Section {
            ForEach(languages, id: \.self) { code in
                HStack {
                    Text(Self.name(of: code))
                    Spacer()
                    Button("Remove \(Self.name(of: code))", systemImage: "minus.circle") { languages.removeAll { $0 == code } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .disabled(languages.count == 1)
                }
            }
            Menu("Add Language") {
                ForEach(Self.all.filter { !languages.contains($0.code) }, id: \.code) { language in
                    Button(language.name) { languages.append(language.code) }
                }
            }
            .fixedSize()
        } header: {
            Text("Languages")
        } footer: {
            Text("Voicedeck picks one of these for each dictation. Add only the ones you speak: fewer means faster and more accurate.")
        }
    }

    private static func name(of code: String) -> String {
        Locale.current.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code
    }
}
