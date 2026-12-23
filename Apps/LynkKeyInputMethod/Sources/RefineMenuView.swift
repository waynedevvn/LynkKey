import LynkKeyInputMethodCore
import LynkKeyShared
import SwiftUI

/// The menu of a text: a line for any request, and the few things likely wanted (`RefineOffer`).
struct RefineMenuView: View {
    @Observable
    final class State {
        /// What the user has typed into the menu.
        var request = ""
        var showsMore = false
    }

    /// What to do with the text the user copied.
    enum CopiedJob { case reply, correct, clarify, translate }

    enum Choice {
        case action(RefineAction)
        case typed, more, addService
        case copied(CopiedJob)
    }

    let offer: RefineOffer
    let state: State
    let choose: (Choice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if offer.takesRequest {
                request(offer.words == 0 ? "Say what to write…" : "Say what to change…")
                    .padding(.bottom, offer.words == 0 && !offer.replies ? 0 : 8)
            }
            ForEach(offer.first, id: \.self, content: row)
            if offer.replies, offer.words == 0 {
                Text("The text you copied")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 5)
                row(Text("Reply"), .reply, .copied(.reply))
                row(Text(RefineAction.correct.title), .mistakes, .copied(.correct))
                row(Text(RefineAction.clarify.title), .rewrite, .copied(.clarify))
                row(Text("Translate"), .translate, .copied(.translate))
            }
            if !offer.takesRequest {
                addService
            } else if state.showsMore {
                line
                ForEach(offer.more, id: \.self, content: row)
                if offer.replies { reply }
                Text("\(offer.words) words")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
            } else if !offer.more.isEmpty {
                row(Text("More"), .more, .more)
            }
        }
        .padding(.vertical, 14)
        .foregroundStyle(PanelInk.text)
        .frame(width: 259)
    }

    private var line: some View {
        Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 20)
            .padding(.vertical, 6)
    }

    /// Smaller than the jobs above it, as it does none: it opens the form for a service.
    private var addService: some View {
        Button {
            choose(.addService)
        } label: {
            Text("Add AI to rewrite and translate…")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .frame(height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 6))
        .padding(.horizontal, 8)
    }

    private var reply: some View {
        row(Text("Reply to What I Copied"), .reply, .copied(.reply))
    }

    private func row(_ action: RefineAction) -> some View {
        row(Text(action.title), action.glyph, .action(action))
    }

    private func row(_ title: Text, _ glyph: LynkGlyph.Name, _ choice: Choice) -> some View {
        PanelRow(title: title, glyph: LynkGlyph(glyph, size: 17)) { choose(choice) }
            .padding(.horizontal, 8)
    }

    /// Shows the keys typed while the menu is open (`AskLine`): the app keeps the keyboard.
    private func request(_ hint: LocalizedStringKey) -> some View {
        HStack(spacing: 7) {
            LynkGlyph(.compose, size: 16)
            if state.request.isEmpty {
                Text(hint).foregroundStyle(.secondary)
            } else {
                Text(verbatim: state.request).truncationMode(.head)
            }
            Spacer(minLength: 0)
            if !state.request.isEmpty {
                Button {
                    choose(.typed)
                } label: {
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

/// Messages to send next; a click writes one in the field, to change or send.
struct ReplyChoicesView: View {
    let choices: ReplyChoices
    let choose: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            (choices.name.map { Text("Reply to \($0)") } ?? Text("Reply"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 3)
                .padding(.bottom, 4)
            ForEach(choices.replies, id: \.self) { reply in
                Button {
                    choose(reply)
                } label: {
                    Text(verbatim: reply)
                        .font(.system(size: 13))
                        .lineLimit(4)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                }
                .buttonStyle(LitButtonStyle(corner: 8))
            }
        }
        .foregroundStyle(PanelInk.text)
        .padding(8)
        .frame(width: 330)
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
