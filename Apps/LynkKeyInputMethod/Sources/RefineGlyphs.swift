import LynkKeyShared
import SwiftUI

extension RefineAction {
    var title: LocalizedStringKey {
        switch self {
        case .correct: "Fix Mistakes"
        case .clarify: "Make It Better"
        case .shorten: "Concise"
        case .formal: "Professional"
        case .friendly: "Friendly"
        case .expand: "More Detail"
        case .natural: "More Natural"
        case .summarize: "Summarize"
        case .keyPoints: "Key Points"
        case .compose: "Write from This"
        case .otherWords: "Other Words"
        case .readerView: "How It Reads"
        case .ask: "Your Request"
        case .reply: "Reply"
        case .replyHere: "Reply in This Chat"
        case .translate(.english): "Translate to English"
        case .translate(.vietnamese): "Translate to Vietnamese"
        }
    }

    /// Beside a result, as a change to it.
    var asChange: LocalizedStringKey {
        switch self {
        case .shorten: "Shorter"
        case .friendly: "Friendlier"
        case .formal: "More Formal"
        default: title
        }
    }

    var glyph: LynkGlyph.Name {
        switch self {
        case .correct: .mistakes
        case .clarify: .rewrite
        case .shorten: .concise
        case .formal: .formal
        case .friendly: .friendly
        case .expand: .expand
        case .natural: .natural
        case .summarize: .summary
        case .keyPoints: .keyPoints
        case .compose, .ask: .compose
        case .reply, .replyHere: .reply
        case .otherWords: .otherWords
        case .readerView: .reader
        case .translate: .translate
        }
    }
}

/// Lines of text inside an arrow turning back: the original.
struct OriginalGlyph: View {
    var body: some View {
        ZStack {
            Image(systemName: TurningArrow.counterclockwise)
            Image(systemName: "text.alignleft").font(.system(size: 5.5, weight: .bold))
                .offset(y: 0.8)
        }
    }
}

private enum TurningArrow {
    static var counterclockwise: String { name("counterclockwise") }
    private static func name(_ way: String) -> String {
        if #available(macOS 15, *) { return "arrow.trianglehead.\(way)" }
        return "arrow.\(way)"
    }
}

/// Lights up under the pointer. The numbers are those of the system's Writing Tools.
struct LitButtonStyle: ButtonStyle {
    let corner: CGFloat
    var resting = 0.0
    @State private var isOver = false
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        // Glass washes a tint of `.primary` out.
        let ink = scheme == .dark ? Color.white : .black
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        configuration.label
            .background(
                shape.fill(
                    ink.opacity(
                        configuration.isPressed ? resting + 0.1 : isOver ? resting + 0.05 : resting)
                )
            )
            .contentShape(shape)
            .onHover { isOver = $0 }
    }
}

/// One line of a panel: an icon and what it does.
struct PanelRow<Glyph: View>: View {
    let title: Text
    let glyph: Glyph
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                glyph
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 18)
                    .padding(.trailing, 8.5)
                title.font(.system(size: 13, weight: .medium))
                Spacer(minLength: 12)
            }
            .padding(.leading, 12)
            .frame(height: 30)
        }
        .buttonStyle(LitButtonStyle(corner: 6))
    }
}
