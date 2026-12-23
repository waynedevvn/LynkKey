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
        /// Nothing is written yet.
        case blank
    }

    /// What the user has typed into the menu, and the text it is about.
    @Observable
    final class Typed {
        var request = ""
    }

    let offer: Offer
    let typed: Typed
    /// Of the text the menu is about.
    let words: Int
    /// There is a copied text to answer.
    let canReply: Bool
    /// The likelier direction comes first.
    let translation: RefineAction
    let choose: (RefineAction) -> Void
    /// Does what was typed.
    let ask: () -> Void
    let reply: () -> Void
    let addService: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch offer {
            case .blank:
                request("Say what to write…")
                if canReply { line }
                replyRow
            case .everything:
                request("Say what to change…")
                    .padding(.bottom, 10)
                tiles(.correct, .clarify)
                line
                rows([.friendly, .formal, .natural, .shorten, .expand])
                line
                rows([.summarize, .keyPoints, .compose])
                replyRow
                line
                rows([.readerView])
                line
                rows([translation, otherTranslation])
                Text("\(words) words")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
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

    /// Shows the keys typed while the menu is open (`AskLine`): the app keeps the keyboard.
    private func request(_ hint: LocalizedStringKey) -> some View {
        HStack(spacing: 7) {
            LynkGlyph(.compose, size: 16)
            if typed.request.isEmpty {
                Text(hint).foregroundStyle(.secondary)
            } else {
                Text(verbatim: typed.request).truncationMode(.head)
            }
            Spacer(minLength: 0)
            if !typed.request.isEmpty {
                Button(action: ask) {
                    Image(systemName: "arrow.up.circle.fill").font(.system(size: 17))
                        .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Your Request"))
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(height: 32)
        .background(.primary.opacity(0.07), in: Capsule())
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var replyRow: some View {
        if canReply {
            PanelRow(
                title: Text("Reply to What I Copied"), glyph: LynkGlyph(.friendly, size: 17),
                action: reply
            )
            .padding(.horizontal, 8)
        }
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
