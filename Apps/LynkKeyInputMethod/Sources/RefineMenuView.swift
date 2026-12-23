import LynkKeyShared
import SwiftUI

/// What to do with the text, laid out as the system's Writing Tools.
struct RefineMenuView: View {
    /// The likelier direction comes first.
    let translation: RefineAction
    let choose: (RefineAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                tile(.correct)
                tile(.clarify)
            }
            .padding(.horizontal, 16)
            line
            rows([.friendly, .formal, .shorten])
            line
            rows([
                translation,
                translation == .translate(.english)
                    ? .translate(.vietnamese) : .translate(.english),
            ])
        }
        .padding(.vertical, 16)
        .foregroundStyle(PanelInk.text)
        .frame(width: 259)
    }

    private var line: some View {
        Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 20).padding(.top, 10)
            .padding(.bottom, 5)
    }

    private func tile(_ action: RefineAction) -> some View {
        Button {
            choose(action)
        } label: {
            VStack(spacing: 3) {
                action.glyph.font(.system(size: 15.5, weight: .medium)).frame(height: 18)
                Text(action.title).font(.system(size: 13, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48.5)
        }
        .buttonStyle(LitButtonStyle(corner: 12, resting: 0.05))
    }

    private func rows(_ actions: [RefineAction]) -> some View {
        VStack(spacing: 0) {
            ForEach(actions, id: \.self) { action in
                PanelRow(title: Text(action.title), glyph: action.glyph) { choose(action) }
            }
        }
        .padding(.horizontal, 8)
    }
}
