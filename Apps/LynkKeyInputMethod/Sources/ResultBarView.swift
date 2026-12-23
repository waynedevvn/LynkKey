import LynkKeyInputMethodCore
import LynkKeyShared
import SwiftUI

/// A small bar above the text while it is worked on and once it is replaced: what happened, and
/// the one thing the user may want, the old text back. The new text already stands in the app and
/// its changed words can be clicked, so nothing here has to be pressed.
struct ResultBarView: View {
    enum Stage: Equatable {
        case working
        /// The new text stands in the app, with `changes` words corrected; or the user's own does.
        case shown(changes: Int, original: Bool)
        /// The next key is the user's.
        case hint(LocalizedStringResource)
        /// The new text was put where Lynk Key cannot see it.
        case written
        case failed(RefineProblem)
        /// The app gave no text, too much of it, or changed it meanwhile.
        case notice(LocalizedStringResource)
        /// A card shows the answer instead of the bar.
        case card
    }

    static let margin: CGFloat = 20

    let action: RefineAction?
    let stage: Stage
    let act: (Act) -> Void

    enum Act {
        case swap, again, close
        /// Something more about the text that is there.
        case change(RefineAction)
    }

    var body: some View {
        HStack(spacing: 4) {
            HStack(spacing: 6) {
                icon.font(.system(size: 13, weight: .medium)).frame(width: 16)
                title.font(.system(size: 13, weight: .medium)).lineLimit(1)
            }
            .padding(.leading, 11)
            .padding(.trailing, 5)
            if case .shown(_, original: false) = stage {
                ForEach(RefineOffer.next(after: action), id: \.self) { next in
                    Button {
                        act(.change(next))
                    } label: {
                        Text(next.asChange).font(.system(size: 12)).padding(.horizontal, 9)
                            .frame(height: 22)
                    }
                    .buttonStyle(LitButtonStyle(corner: 11))
                }
            }
            if canAskAgain {
                round(LynkGlyph(.rewrite, size: 15), Text("Try Again"), .again)
            }
            if case .shown(let changes, let original) = stage, action != .correct || changes > 0 {
                Button {
                    act(.swap)
                } label: {
                    Text(original ? "Redo" : "Undo")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 10)
                        .frame(height: 22)
                }
                .buttonStyle(LitButtonStyle(corner: 11, resting: 0.09))
            }
            round(
                Image(systemName: "xmark").font(.system(size: 9.5, weight: .bold)), Text("Close"),
                .close
            )
            .opacity(0.65)
        }
        .padding(.trailing, 5)
        .foregroundStyle(PanelInk.text)
        .frame(height: 32)
        .fixedSize()
        .panelBackground(Capsule())
        // Room for the shadow.
        .padding(Self.margin)
        .environment(\.controlActiveState, .key)
    }

    @ViewBuilder private var icon: some View {
        switch stage {
        case .working: ProgressView().controlSize(.small).scaleEffect(0.85)
        case .shown(_, original: true): OriginalGlyph()
        case .shown where action == .correct:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .hint: Image(systemName: "command").foregroundStyle(.tint)
        case .written: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .shown: action.map { LynkGlyph($0.glyph, size: 15) }
        case .card: EmptyView()
        case .failed, .notice:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
    }

    private var title: Text {
        switch stage {
        case .working: Text("Working…")
        case .shown(_, original: true): Text("Original")
        case .shown(let changes, _) where action == .correct:
            changes == 0 ? Text("No mistakes found") : Text("\(changes) fixed")
        case .shown: action.map { Text($0.title) } ?? Text(verbatim: "")
        case .written: Text("Done. ⌘Z to undo")
        case .failed(.noService): Text("Add an AI service in Lynk Key Settings")
        case .failed(.wrongKey(let name)): Text("The key for \(name) doesn’t work")
        case .failed(.noCredit(let name)): Text("\(name) is out of credit")
        case .failed(.offline): Text("No connection")
        case .failed(.failed): Text("That didn’t work")
        case .notice(let text), .hint(let text): Text(text)
        case .card: Text(verbatim: "")
        }
    }

    private var canAskAgain: Bool {
        switch stage {
        case .shown(_, original: false): action != .correct
        case .failed(.failed), .failed(.offline): true
        default: false
        }
    }

    private func round(_ glyph: some View, _ name: Text, _ what: Act) -> some View {
        Button {
            act(what)
        } label: {
            glyph.frame(width: 22, height: 22)
        }
        .buttonStyle(LitButtonStyle(corner: 11))
        .help(name)
        .accessibilityLabel(name)
    }
}
