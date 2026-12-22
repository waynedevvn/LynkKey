import DauShared
import SwiftUI

/// The bar above the text while it is worked on and once it is replaced, as the system's Writing
/// Tools show it.
struct ResultBarView: View {
    enum Stage: Equatable {
        case working
        /// The new text stands in the app, with `changes` words marked.
        case shown(changes: Int, original: Bool)
        case failed(RefineProblem)
        /// The app gave no text, too much of it, or changed it meanwhile.
        case notice(LocalizedStringResource)
    }

    let action: RefineAction?
    let stage: Stage
    /// The changed words are marked, so there is something to step through.
    let steps: Bool
    let act: (Act) -> Void

    enum Act { case cancel, revert, original, again, previous, next, done }

    var body: some View {
        HStack(spacing: 6) {
            left
            heading.padding(.horizontal, 6)
            right
        }
        .padding(.horizontal, 6)
        .foregroundStyle(PanelInk.text)
        .frame(height: 36)
        .fixedSize()
        .panelBackground(Capsule())
        // Room for the shadow.
        .padding(12)
        .environment(\.controlActiveState, .key)
    }

    private var heading: some View {
        VStack(spacing: 0) {
            title.font(.system(size: 13, weight: .semibold))
            if let detail { detail.font(.system(size: 11)) }
        }
        .lineLimit(1)
    }

    private var title: Text {
        switch stage {
        case .notice(let text): Text(text)
        case .failed(.noTool): Text("No AI tool found")
        case .failed(.signedOut(let tool)): Text("Sign in to \(tool) first")
        case .failed(.failed): Text("That didn’t work")
        case .working, .shown: action.map { Text($0.title) } ?? Text(verbatim: "")
        }
    }

    private var detail: Text? {
        switch stage {
        case .working: Text("Working…")
        case .shown(_, original: true): Text("Original")
        case .shown(let changes, _) where action == .correct:
            changes == 0 ? Text("No mistakes found") : Text("\(changes) changes")
        default: nil
        }
    }

    @ViewBuilder private var left: some View {
        switch stage {
        case .working:
            ProgressView().controlSize(.small).padding(.leading, 8)
        case .shown(_, let original):
            button(Text("Revert"), .revert)
            Button {
                act(.original)
            } label: {
                OriginalGlyph()
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(original ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .frame(width: 28, height: 24)
            }
            .buttonStyle(LitButtonStyle(corner: 12, resting: 0.09))
            .help(Text("Show Original"))
            .accessibilityLabel(Text("Show Original"))
        case .failed, .notice:
            Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                .padding(.leading, 6)
        }
    }

    @ViewBuilder private var right: some View {
        switch stage {
        case .working:
            button(Text("Cancel"), .cancel)
        case .shown(let changes, original: false) where changes > 0 && steps:
            HStack(spacing: 0) {
                arrow("chevron.left", .previous).accessibilityLabel(Text("Previous"))
                Rectangle().fill(PanelInk.line).frame(width: 1, height: 14)
                arrow("chevron.right", .next).accessibilityLabel(Text("Next"))
            }
            .background(Capsule().fill(.primary.opacity(0.09)))
            done
        case .shown where action != .correct:
            again
            done
        case .failed(.failed):
            again
            done
        case .shown, .failed, .notice:
            done
        }
    }

    private var again: some View {
        Button {
            act(.again)
        } label: {
            RewriteGlyph().font(.system(size: 13, weight: .medium)).frame(width: 28, height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 12, resting: 0.09))
        .help(Text("Try Again"))
        .accessibilityLabel(Text("Try Again"))
    }

    private var done: some View {
        Button {
            act(.done)
        } label: {
            Text("Done")
                .font(.system(size: 13))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 24)
                .background(Capsule().fill(.tint))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func button(_ title: Text, _ what: Act) -> some View {
        Button {
            act(what)
        } label: {
            title.font(.system(size: 13)).padding(.horizontal, 12)
                .frame(height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 12, resting: 0.09))
    }

    private func arrow(_ symbol: String, _ what: Act) -> some View {
        Button {
            act(what)
        } label: {
            Image(systemName: symbol).font(.system(size: 11.5, weight: .medium))
                .frame(width: 24, height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 12))
    }
}
