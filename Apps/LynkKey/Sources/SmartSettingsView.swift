import LynkKeyShared
import SwiftUI

/// "Smart Typing" (D4, D20, D21–D23): each switch with what it does to a word.
struct SmartSettingsView: View {
    @Environment(SettingsModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let method = model.settings.typingMethod
        SettingsPage {
            Section {
                PaneHeader(.smart, Text("Lynk Key knows Vietnamese spelling, so you type less."))
            }

            Section {
                Toggle(isOn: $model.settings.autoRestore) {
                    Text("Restore non-Vietnamese words")
                    Text("A word that isn’t Vietnamese stays as you typed it")
                }
                VStack(alignment: .leading, spacing: 8) {
                    WrappingHStack {
                        ForEach(SettingsSamples.restore(method)) { ExampleChips(example: $0) }
                    }
                    let wins = SettingsSamples.vietnameseWins(method)
                    let keep = SettingsSamples.keepOriginal(method)
                    Subtitle(
                        Text(
                            "“\(wins.keys)” is also Vietnamese, so it gives “\(wins.result)”. For “\(keep.result)”, type “\(keep.keys)”."
                        ))
                }
            }

            Section {
                Toggle(isOn: $model.settings.addMarksToTypedWords) {
                    Text("Add marks to typed words")
                    // D20: only the text right before the cursor, never with an "Underline" rule.
                    Text(
                        "Put the cursor right after a word, then type a mark key. Not available in apps with an “Underline” rule."
                    )
                }
                WrappingHStack {
                    ExampleChips(example: SettingsSamples.addMarks(method))
                }
            }

            Section(header: Text("Advanced")) {
                AdvancedOptions(settings: $model.settings)
            }
        }
    }
}

/// The two mutually exclusive advanced switches (D22).
struct AdvancedOptions: View {
    @Binding var settings: LynkKeySettings

    var body: some View {
        Toggle(isOn: $settings.consonantShortcuts) {
            Text("Consonant shortcuts")
            Text(shortcutsHint)
        }
        Toggle(isOn: $settings.allowZFWJ) {
            Text("Allow consonants z, f, w, j")
            Text(zfwjHint)
        }
    }

    private var shortcutsHint: String {
        // D21; w → qu exists only in VNI (D23). D22: say that this turns the other off.
        String(
            localized:
                "Word start: f → ph, j → gi (VNI also w → qu) · Word end: g → ng, h → nh, k → ch. Turns off Allow consonants z, f, w, j."
        )
    }

    private var zfwjHint: String {
        // D22, D23: in Telex a leading w is always ư, noted only while Telex is used.
        settings.typingMethod == .telex
            ? String(
                localized:
                    "For loanwords and names. In Telex, w at the start of a word stays ư. Turns off Consonant shortcuts."
            )
            : String(localized: "For loanwords and names. Turns off Consonant shortcuts.")
    }
}
