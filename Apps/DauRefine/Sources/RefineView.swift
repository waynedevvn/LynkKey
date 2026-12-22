import DauRefine
import DauShared
import SwiftUI

/// The panel: what to do, the new text with its changes marked, and each change to take or leave.
struct RefineView: View {
    let model: RefineModel
    let copy: (String) -> Void
    let close: () -> Void

    static let width: CGFloat = 480

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !model.isNotice {
                ActionBar(model: model)
                Divider()
                if case .translate(let target) = model.action {
                    DirectionMenu(model: model, target: target)
                }
            }
            content
            footer
        }
        .padding(12)
        .frame(width: Self.width, alignment: .leading)
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .working:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Working…").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        case .changes(let changes, let note):
            if changes.changes.isEmpty {
                Label("No mistakes found", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                Scrolling(maxHeight: 200) { Text(Self.marked(changes)).textSelection(.enabled) }
                Scrolling(maxHeight: 150) {
                    ForEach(changes.changes) { change in
                        ChangeRow(change: change) { model.toggle(change.id) }
                    }
                }
                Note(text: note)
            }
        case .translation(let text, let note):
            Scrolling(maxHeight: 280) { Text(text).textSelection(.enabled) }
            Note(text: note)
        case .notice(let notice):
            message(Self.text(of: notice))
        case .failed(let error):
            message(Self.text(of: error))
        case .textChanged(let text):
            message(Text("The text has changed"))
            Scrolling(maxHeight: 200) { Text(text).textSelection(.enabled) }
        }
    }

    private func message(_ text: Text) -> some View {
        Label {
            text
        } icon: {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
    }

    private var footer: some View {
        HStack {
            if let result = model.result {
                Button("Copy") { copy(result) }
            }
            if case .failed = model.phase {
                Button("Try Again") { model.retry() }
            }
            Spacer()
            Button(model.canReplace ? "Cancel" : "Close", action: close)
                .help(Text(verbatim: "Esc"))
            if model.canReplace {
                Button("Replace") { model.accept() }
                    .buttonStyle(.borderedProminent)
                    .help(Text(verbatim: "Return"))
            }
        }
    }

    /// The new text: added words tinted, dropped ones struck through, refused changes in their old form.
    static func marked(_ changes: TextChanges) -> AttributedString {
        var result = AttributedString()
        for piece in changes.pieces {
            switch piece {
            case .same(let text):
                result += AttributedString(text)
            case .change(let change) where !change.accepted:
                result += AttributedString(change.before)
            case .change(let change):
                var before = AttributedString(change.before)
                before.strikethroughStyle = .single
                before.foregroundColor = .secondary
                var after = AttributedString(change.after)
                after.foregroundColor = .accentColor
                after.inlinePresentationIntent = .stronglyEmphasized
                // A thin space keeps “fail” and “fails” apart.
                let gap = change.before.isEmpty || change.after.isEmpty ? "" : "\u{2009}"
                result += before + AttributedString(gap) + after
            }
        }
        return result
    }

    static func text(of notice: RefineNotice) -> Text {
        switch notice {
        case .nothingToRead: Text("Dấu can’t read the text here")
        case .tooLong: Text("This text is too long")
        }
    }

    static func text(of error: RefineError) -> Text {
        switch error {
        case .noTool: Text("No AI tool found")
        case .signedOut(let tool): Text("Sign in to \(tool.name) first")
        case .timedOut, .failed, .cancelled: Text("That didn’t work")
        }
    }
}

/// One button per action.
private struct ActionBar: View {
    let model: RefineModel

    var body: some View {
        HStack(spacing: 2) {
            button("Correct", .correct)
            button("Clearer", .clarify)
            button("Shorter", .shorten)
            button("Formal", .formal)
            button("Friendly", .friendly)
            button("Translate", model.translation)
        }
    }

    private func button(_ title: LocalizedStringKey, _ action: RefineAction) -> some View {
        Toggle(
            title,
            isOn: Binding(get: { model.action == action }, set: { _ in model.choose(action) })
        )
        .toggleStyle(.button)
        .buttonStyle(.accessoryBar)
    }
}

/// The direction of the translation, with a menu for the other one.
private struct DirectionMenu: View {
    let model: RefineModel
    let target: RefineLanguage

    var body: some View {
        Menu {
            direction("To English", .english)
            direction("To Vietnamese", .vietnamese)
        } label: {
            Text(target == .english ? "To English" : "To Vietnamese")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func direction(_ title: LocalizedStringKey, _ language: RefineLanguage) -> some View {
        Toggle(
            title,
            isOn: Binding(
                get: { language == target }, set: { _ in model.choose(.translate(language)) }))
    }
}

/// “before → after · reason”, with a checkbox to take or leave the change.
private struct ChangeRow: View {
    let change: TextChanges.Change
    let toggle: () -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { change.accepted }, set: { _ in toggle() })) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(summary)
                if let reason = change.reason {
                    Text(reason).foregroundStyle(.secondary)
                }
            }
        }
        .toggleStyle(.checkbox)
    }

    private var summary: LocalizedStringKey {
        let before = change.before.trimmingCharacters(in: .whitespacesAndNewlines)
        let after = change.after.trimmingCharacters(in: .whitespacesAndNewlines)
        if after.isEmpty { return before.isEmpty ? "Fix spacing" : "Remove “\(before)”" }
        return before.isEmpty ? "Add “\(after)”" : "“\(before)” → “\(after)”"
    }
}

private struct Note: View {
    let text: String

    var body: some View {
        if !text.isEmpty {
            Text(text).font(.callout).foregroundStyle(.secondary)
        }
    }
}

/// As tall as its content up to `maxHeight`, then it scrolls.
private struct Scrolling<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            column
            ScrollView { column }
        }
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
