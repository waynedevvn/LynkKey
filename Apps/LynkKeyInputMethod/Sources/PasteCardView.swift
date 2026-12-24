import LynkKeyShared
import SwiftUI

/// The new text where Lynk Key cannot put it in place itself: the user reads it first, and it is
/// already copied for ⌘V.
struct PasteCardView: View {
    let action: RefineAction
    let text: String
    /// Whether ⌘V takes the place of an old text.
    var replaces = true
    let close: () -> Void
    @State private var copies = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                HintTitle(action.hint)
                Spacer(minLength: 12)
                CopyButton(text: text) { copies += 1 }
                PanelTool(.close, Text("Close"), action: close)
            }
            .padding(.leading, 16)
            .padding(.trailing, 9)
            .frame(height: 40)
            ScrollView {
                Text(verbatim: text)
                    .typeface(size: 13.5)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 13)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 240)
            .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(PanelInk.line).frame(height: 1)
            HStack(spacing: 6) {
                Image(systemName: "command").foregroundStyle(.tint)
                Text(replaces ? "Press ⌘V to replace the original" : "Press ⌘V to put it here")
            }
            .typeface(size: 12, weight: .medium)
            .padding(.horizontal, 16)
            .frame(height: 36)
        }
        .foregroundStyle(PanelInk.text)
        .frame(width: 360)
        .tellsCopies(copies)
    }
}

extension RefineAction {
    /// What Lynk has done, over its result.
    fileprivate var hint: LocalizedStringKey {
        switch self {
        case .translate: "Lynk translates:"
        case .correct: "Lynk tidies spelling:"
        case .compose, .reply, .ask, .summarize, .keyPoints: "Lynk drafts:"
        default: "Lynk polishes:"
        }
    }
}
