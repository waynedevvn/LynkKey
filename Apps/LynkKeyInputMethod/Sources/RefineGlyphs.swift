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
        case .reply: .reply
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
                title.typeface(size: 13, weight: .medium)
                Spacer(minLength: 12)
            }
            .padding(.leading, 12)
            .frame(height: 30)
        }
        .buttonStyle(LitButtonStyle(corner: 6))
    }
}
