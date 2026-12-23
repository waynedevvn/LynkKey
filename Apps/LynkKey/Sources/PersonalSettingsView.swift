import LynkKeyShared
import SwiftUI

/// "Your Style" (D46): how the AI writes for this user, and the words that are never wrong.
struct PersonalSettingsView: View {
    @Environment(SettingsModel.self) private var model
    @State private var word = ""

    var body: some View {
        @Bindable var model = model
        SettingsPage {
            Section {
                PaneHeader(.personal, Text("What the AI writes for you sounds like you."))
            }

            Section {
                TextField(
                    "How you write", text: $model.settings.voice,
                    prompt: Text(
                        "Short and friendly, no exclamation marks. Or paste a message you wrote."
                    ), axis: .vertical
                )
                .labelsHidden()
                .lineLimit(5...10)
                .onChange(of: model.settings.voice) {
                    if model.settings.voice.count > LynkKeySettings.maxVoice {
                        model.settings.voice = String(
                            model.settings.voice.prefix(LynkKeySettings.maxVoice))
                    }
                }
            } header: {
                SectionHeader(
                    title: Text("How you write"),
                    description: Text("Used to rewrite and to write from your notes."))
            }

            Section {
                HStack {
                    TextField("New word", text: $word, prompt: Text("A name or a term"))
                        .labelsHidden()
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(word.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if !model.settings.ownWords.isEmpty {
                    WrappingHStack(spacing: 8) {
                        ForEach(model.settings.ownWords, id: \.self) { word in
                            WordChip(word: word) {
                                model.settings.ownWords.removeAll { $0 == word }
                            }
                        }
                    }
                }
            } header: {
                SectionHeader(
                    title: Text("Your words"),
                    description: Text("Never pointed out, never changed."))
            }
        }
    }

    private func add() {
        model.settings.learn(word)
        word = ""
    }
}

/// One of the user's words, with the button that forgets it.
private struct WordChip: View {
    let word: String
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 5) {
            Text(verbatim: word).font(.system(size: 12)).lineLimit(1)
            Button(action: remove) {
                Image(systemName: "xmark").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text("Remove “\(word)”"))
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(.fill.tertiary, in: Capsule())
    }
}
