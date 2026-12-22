import AppKit
import DauRefine
import DauShared
import SwiftUI

/// Receives the input method's requests, shows the panel, and quits once it closes.
@MainActor
final class RefineController {
    private let appGroup: String
    private let runner = AIRunner()
    private var port: RefinePort?
    private var panel: RefinePanel?
    private var model: RefineModel?
    private var request: UUID?

    /// The last action used, never its text.
    private static let actionKey = "lastAction"

    /// Nil when the port is taken: another helper is already there.
    init?(appGroup: String) {
        self.appGroup = appGroup
        port = RefinePort(name: RefinePort.helperName(appGroup: appGroup)) { [weak self] in
            self?.receive($0)
        }
        guard port != nil else { return nil }
    }

    private func receive(_ message: RefineMessage) {
        switch message {
        case .begin(let request):
            begin(request)
        case .show(let notice):
            request = nil
            show(RefineModel(notice: notice), at: nil)
        case .accept(let id) where id == request:
            model?.accept()
        case .cancel(let id) where id == request:
            quit()
        case .replaced(let id, let ok) where id == request:
            if ok { quit() } else { model?.replaced(ok: false) }
        case .accept, .cancel, .replaced, .replace, .closed:
            break
        }
    }

    private func begin(_ new: RefineRequest) {
        request = new.id
        let app =
            NSRunningApplication.runningApplications(withBundleIdentifier: new.app).first?
            .localizedName ?? new.app
        let settings = SettingsStore.appGroup()?.load() ?? .defaults
        let asking = Asking(
            runner: runner, tool: settings.aiTool.flatMap(AITool.init(rawValue:)),
            language: Self.shownLanguage)
        let model = RefineModel(
            input: RefineInput(
                app: app, before: new.before, selection: new.selection, after: new.after),
            action: Self.lastAction, asking: asking,
            remember: { Self.lastAction = $0 },
            replace: { [weak self] in self?.tell(.replace(id: new.id, text: $0)) })
        show(model, at: new.anchor)
    }

    private func show(_ model: RefineModel, at caret: CGRect?) {
        self.model?.close()
        panel?.close()
        self.model = model
        let view = RefineView(
            model: model,
            copy: { text in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            },
            close: { [weak self] in self?.quit() })
        panel = RefinePanel(view, caret: caret)
        panel?.show()
    }

    private func tell(_ message: RefineMessage) {
        RefinePort.send(message, to: RefinePort.inputMethodName(appGroup: appGroup))
    }

    /// Closes the panel, then waits for the copies an AI tool saved to be deleted.
    private func quit() {
        model?.close()
        panel?.close()
        if let request { tell(.closed(id: request)) }
        port?.close()
        port = nil
        Task {
            await model?.settle()
            await runner.finishCleanup()
            await Task.detached { RefinePort.flush() }.value
            exit(0)
        }
    }

    nonisolated static var shownLanguage: RefineLanguage {
        Bundle.main.preferredLocalizations.first == "vi" ? .vietnamese : .english
    }

    private static var lastAction: RefineAction {
        get {
            UserDefaults.standard.data(forKey: actionKey)
                .flatMap { try? JSONDecoder().decode(RefineAction.self, from: $0) } ?? .correct
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: actionKey) }
    }

    private struct Asking: RefineAsking {
        let runner: AIRunner
        let tool: AITool?
        let language: RefineLanguage

        func ask(
            _ action: RefineAction, _ input: RefineInput
        ) async throws(RefineError) -> RefineAnswer {
            try await runner.run(action, input, with: tool, notesIn: language)
        }
    }
}
