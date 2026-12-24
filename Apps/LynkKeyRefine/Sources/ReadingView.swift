import LynkKeyRefine
import LynkKeyShared
import SwiftUI

#if canImport(Translation)
    import Translation
#endif

/// What a selected text says: the thing to know first, then the rest.
struct ReadingView: View {
    @Bindable var desk: ReadingDesk
    let close: () -> Void
    let addAI: () -> Void
    /// Counts the copies made, so that each one is told anew.
    @State private var copies = 0
    @State private var showsCopied = false
    @State private var downloads = false
    @FocusState private var isAnswering: Bool
    static let width: CGFloat = 400

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            switch desk.state {
            case .reading: reading
            case .read(let result, let byThisMac):
                ScrollView { content(result).padding(.horizontal, 18).padding(.bottom, 16) }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: 430)
                    .fixedSize(horizontal: false, vertical: true)
                if byThisMac {
                    offer("Translated by this Mac. Add AI to have it explained, and to answer.") {
                        Button("Add AI…", action: addAI)
                    }
                } else if result.kind == .message {
                    answering
                }
            case .needsLanguages:
                offer("To translate on this Mac, download the languages once. It is free.") {
                    Button("Download…") { downloads = true }
                    Button("Add AI…", action: addAI)
                }
            case .nothing(.inPicture): offer("There is no text in this picture.") { EmptyView() }
            case .nothing(.copied): offer("Copy a text or a picture first.") { EmptyView() }
            case .nothing(.selected): offer("Select some text first.") { EmptyView() }
            case .failed(let problem):
                offer(problem.words) {
                    if case .noService = problem {
                        Button("Add AI…", action: addAI)
                    } else {
                        Button("Try Again") { desk.read() }
                    }
                }
            }
        }
        .frame(width: Self.width)
        .overlay(alignment: .bottom) { if showsCopied { copied } }
        .animation(.easeOut(duration: 0.18), value: showsCopied)
        .task(id: copies) {
            guard copies > 0 else { return }
            showsCopied = true
            AccessibilityNotification.Announcement(String(localized: "Copied")).post()
            try? await Task.sleep(for: .seconds(1.6))
            if !Task.isCancelled { showsCopied = false }
        }
        .modifier(
            LanguageDownload(isOn: $downloads, text: desk.text, language: desk.language) {
                desk.read()
            })
    }

    private var title: LocalizedStringKey {
        guard case .read(let result, _) = desk.state else { return "Lynk translates:" }
        return switch result.kind {
        case .message: "Lynk passes it on:"
        case .menu: "Lynk reads the menu:"
        case .listing: "Lynk weighs the offer:"
        case .article: "Lynk sums it up:"
        case .text: "Lynk translates:"
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            HintTitle(title)
            Spacer()
            if case .read(let result, _) = desk.state {
                CopyButton(text: result.plain) { copies += 1 }
            }
            PanelTool(.close, Text("Close"), action: close)
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .frame(height: 46)
        .background(PanelHandle())
    }

    private var copied: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text("Copied")
        }
        .typeface(size: 13, weight: .medium)
        .padding(.horizontal, 13)
        .frame(height: 30)
        .panelBackground(Capsule())
        .padding(.bottom, 12)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var reading: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: desk.text).lineLimit(3).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Reading…").foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func content(_ result: Reading) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !result.items.isEmpty {
                VStack(alignment: .leading, spacing: 11) {
                    ForEach(Array(result.items.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: item.name).fontWeight(.medium)
                                    .chosenTypeface(.body, weight: .medium)
                                Text(verbatim: item.meaning).typeface(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if let price = item.price {
                                Text(verbatim: price).monospacedDigit()
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if !result.points.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    if result.kind != .menu { small("In short") }
                    ForEach(result.points, id: \.self) { point in
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text(verbatim: "•").foregroundStyle(.tint)
                            Text(verbatim: point)
                        }
                    }
                }
            }
            if !result.translation.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    if !result.points.isEmpty { small("Translation") }
                    Text(verbatim: result.translation).lineSpacing(2.5)
                }
            }
            if !result.terms.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    small("Worth knowing")
                    ForEach(Array(result.terms.enumerated()), id: \.offset) { _, term in
                        Text(verbatim: term.term).fontWeight(.medium)
                            + Text(verbatim: "  " + term.meaning).foregroundStyle(.secondary)
                    }
                }
                .typeface(.callout)
            }
        }
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func small(_ text: LocalizedStringKey) -> some View {
        Text(text).typeface(.subheadline, weight: .medium).foregroundStyle(.secondary)
    }

    /// The user says what to answer in their language; it is written in the sender's.
    @ViewBuilder
    private var answering: some View {
        Divider()
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("What do you want to answer?", text: $desk.note, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($isAnswering)
                    .onAppear { isAnswering = true }
                    .onSubmit { desk.writeAnswer() }
                if desk.answer == .writing {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        desk.writeAnswer()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 20))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(
                        desk.note.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint)
                    )
                    .disabled(desk.note.isEmpty)
                    .accessibilityLabel(Text("Write the Answer"))
                }
            }
            switch desk.answer {
            case .written(let text):
                HStack(alignment: .top) {
                    Text(verbatim: text).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 10)
                    CopyButton(text: text) { copies += 1 }
                }
            case .failed(let problem): Text(problem.words).foregroundStyle(.secondary)
            case .none, .writing: EmptyView()
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }

    private func offer(
        _ text: LocalizedStringKey, @ViewBuilder buttons: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { buttons() }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CopyButton: View {
    let text: String
    let done: () -> Void
    @State private var hasCopied = false

    var body: some View {
        PanelTool(hasCopied ? .copied : .copy, Text(hasCopied ? "Copied" : "Copy")) {
            guard Clipboard.put(text) else { return }
            hasCopied = true
            done()
        }
        .onChange(of: text) { hasCopied = false }
    }
}

@MainActor
enum Clipboard {
    /// - Returns: whether it is there now.
    static func put(_ text: String) -> Bool {
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(text, forType: .string)
    }
}

extension RefineProblem {
    var words: LocalizedStringKey {
        switch self {
        case .noService: "To translate, connect an AI service."
        case .wrongKey: "The service doesn’t take this key."
        case .noCredit: "This account is out of credit."
        case .offline: "Can’t reach the service. Check your connection."
        case .failed: "That didn’t work."
        }
    }
}

/// macOS's own window to download the languages of `text` and the reader.
private struct LanguageDownload: ViewModifier {
    @Binding var isOn: Bool
    let text: String
    let language: RefineLanguage
    let done: () -> Void

    func body(content: Content) -> some View {
        #if canImport(Translation)
            if #available(macOS 15, *) {
                content.translationTask(
                    isOn
                        ? .init(
                            source: MacTranslation.language(of: text), target: language.locale)
                        : nil
                ) { session in
                    // Handed over by macOS for this task alone; the type is not marked Sendable.
                    nonisolated(unsafe) let session = session
                    let isReady = (try? await session.prepareTranslation()) != nil
                    isOn = false
                    if isReady { done() }
                }
            } else {
                content
            }
        #else
            content
        #endif
    }
}
