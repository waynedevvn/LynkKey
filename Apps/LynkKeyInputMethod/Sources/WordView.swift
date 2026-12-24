import LynkKeyShared
import SwiftUI

/// What a click on an underlined word shows: the right word to take, or, once the text was
/// corrected, what the user had written.
struct WordView: View {
    let mistake: Mistake
    /// The correction already stands in the text.
    let applied: Bool
    let others: Int
    let act: (Act) -> Void

    enum Act { case fix, fixAll, ignore, learn }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !applied {
                SuggestionTitle()
                    .padding(.horizontal, 12)
                    .padding(.top, 3)
                (mistake.isSpelling ? Text("Spelling") : Text("Grammar or wrong word"))
                    .typeface(size: 11)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.top, 3)
                    .padding(.bottom, 5)
            }
            if applied {
                PanelRow(title: Text("Use “\(shown(mistake.after))”"), glyph: OriginalGlyph()) {
                    act(.fix)
                }
            } else {
                PanelRow(
                    title: replacement, glyph: Image(systemName: "checkmark").foregroundStyle(.tint)
                ) { act(.fix) }
                Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 12).padding(
                    .vertical, 5)
                if others > 0 {
                    PanelRow(
                        title: Text("Fix All"), glyph: Image(systemName: "text.badge.checkmark")
                    ) { act(.fixAll) }
                }
                PanelRow(title: Text("Ignore"), glyph: Image(systemName: "xmark")) { act(.ignore) }
                if mistake.isSpelling {
                    PanelRow(title: Text("Learn Word"), glyph: Image(systemName: "plus")) {
                        act(.learn)
                    }
                }
            }
        }
        .foregroundStyle(PanelInk.text)
        .padding(8)
        .frame(minWidth: 150)
        .fixedSize()
    }

    private var replacement: Text {
        let after = shown(mistake.after)
        return after.isEmpty ? Text("Remove") : Text(verbatim: after).fontWeight(.semibold)
    }

    private func shown(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
