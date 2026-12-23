import LynkKeyShared
import SwiftUI

/// What to do with the text, laid out as the system's Writing Tools.
struct RefineMenuView: View {
    enum Offer {
        case everything
        /// A word or two is selected: other words for it.
        case words
        /// No AI service: this Mac corrects, and does nothing else well enough.
        case correctOnly
    }

    let offer: Offer
    /// The likelier direction comes first.
    let translation: RefineAction
    let choose: (RefineAction) -> Void
    let addService: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch offer {
            case .everything:
                tiles(.correct, .clarify)
                line
                rows([.friendly, .formal, .natural, .shorten, .expand])
                line
                rows([.summarize, .keyPoints, .compose])
                line
                rows([.readerView])
                line
                rows([translation, otherTranslation])
            case .words:
                tiles(.otherWords, .correct)
                line
                rows([translation, otherTranslation])
            case .correctOnly:
                tiles(.correct)
                line
                PanelRow(
                    title: Text("Rewrite, Translate and More…"),
                    glyph: LynkGlyph(.selection, size: 17),
                    action: addService
                )
                .padding(.horizontal, 8)
            }
        }
        .padding(.vertical, 16)
        .foregroundStyle(PanelInk.text)
        .frame(width: 259)
    }

    private var otherTranslation: RefineAction {
        translation == .translate(.english) ? .translate(.vietnamese) : .translate(.english)
    }

    private var line: some View {
        Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 20).padding(.top, 8)
            .padding(.bottom, 5)
    }

    private func tiles(_ actions: RefineAction...) -> some View {
        HStack(spacing: 10) { ForEach(actions, id: \.self) { tile($0) } }.padding(.horizontal, 16)
    }

    private func tile(_ action: RefineAction) -> some View {
        Button {
            choose(action)
        } label: {
            VStack(spacing: 3) {
                LynkGlyph(action.glyph, size: 19)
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
                PanelRow(title: Text(action.title), glyph: LynkGlyph(action.glyph, size: 17)) {
                    choose(action)
                }
            }
        }
        .padding(.horizontal, 8)
    }
}

/// Other words for the selected ones; a click puts one in their place.
struct OtherWordsView: View {
    let words: [String]
    let choose: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Other Words")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 3)
                .padding(.bottom, 5)
            ForEach(words, id: \.self) { word in
                Button {
                    choose(word)
                } label: {
                    Text(verbatim: word)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .frame(height: 24.5)
                }
                .buttonStyle(LitButtonStyle(corner: 6))
            }
        }
        .foregroundStyle(PanelInk.text)
        .padding(8)
        .frame(minWidth: 150, maxWidth: 320)
        .fixedSize()
    }
}

/// How a reader would take the text.
struct ReaderCardView: View {
    let view: ReaderView

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(view.parts, id: \.part) { part, text in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: part.symbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(part.tint)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(part.title)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text(verbatim: text)
                            .font(.system(size: 13))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(PanelInk.text)
        .padding(16)
        .frame(width: 300, alignment: .leading)
    }
}

extension ReaderView.Part {
    fileprivate var title: LocalizedStringKey {
        switch self {
        case .tone: "Tone"
        case .takeaway: "What They Take from It"
        case .unclear: "What May Be Unclear"
        case .better: "What Would Help"
        }
    }

    fileprivate var symbol: String {
        switch self {
        case .tone: "waveform"
        case .takeaway: "checkmark.circle"
        case .unclear: "questionmark.circle"
        case .better: "lightbulb"
        }
    }

    fileprivate var tint: Color {
        switch self {
        case .tone: .purple
        case .takeaway: .green
        case .unclear: .orange
        case .better: .yellow
        }
    }
}
