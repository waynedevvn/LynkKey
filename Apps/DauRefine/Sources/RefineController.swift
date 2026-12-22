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
    private var idle: Task<Void, Never>?
    private lazy var checker = WritingChecker { [weak self] in self?.tell($0) }
    /// Whether the panel shows what `checker` found.
    private var showsFound = false
    /// Set by the first check: the helper then stays for the next pause.
    private var checks = false
    /// How long the helper stays after the last check, in seconds.
    private static let checkStandby = 180
    /// How long a tool started ahead waits, in seconds.
    private static let standby = 60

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
        case .prepare where model == nil:
            prepare()
        case .begin(let request):
            begin(request)
        case .show(let notice):
            request = nil
            show(RefineModel(notice: notice), at: nil)
        case .accept(let id) where id == request:
            model?.accept()
        case .cancel(let id) where id == request:
            quit()
        case .cancel(let id):
            checker.cancel(id)
        case .check(let request, let help):
            checks = true
            waitIdle(Self.checkStandby)
            checker.check(
                request, help, app: Self.name(of: request.app),
                asking: Checking(runner: runner, tool: Self.tool, language: Self.shownLanguage))
        case .open(let id):
            guard let found = checker.open(id) else {
                tell(.closed(id: id))
                if model == nil { waitIdle(Self.standby) }
                return
            }
            begin(found.request, found.input, known: found.answer)
            showsFound = true
        case .replaced(let id, let ok) where id == request:
            if ok { quit() } else { model?.replaced(ok: false) }
        case .prepare, .accept, .replaced, .replace, .closed, .found, .suggestion:
            break
        }
    }

    /// Starts the AI tool before the user asks, and quits when nobody does.
    private func prepare() {
        // Outlasts `idle`, so that `quit` is what ends the tool and waits for its folder to go.
        Task { await runner.prepare(Self.tool, standby: .seconds(Self.standby * 2)) }
        waitIdle(checks ? Self.checkStandby : Self.standby)
    }

    private func waitIdle(_ seconds: Int) {
        idle?.cancel()
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, model == nil else { return }
            leave()
        }
    }

    private static func name(of app: String) -> String {
        NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.localizedName
            ?? app
    }

    private static var tool: AITool? {
        (SettingsStore.appGroup()?.load() ?? .defaults).aiTool.flatMap(AITool.init(rawValue:))
    }

    private func begin(_ new: RefineRequest) {
        begin(
            new,
            RefineInput(
                app: Self.name(of: new.app), before: new.before, selection: new.selection,
                after: new.after),
            known: nil)
    }

    /// - Parameter known: corrections found already; nil asks for the last action used.
    private func begin(_ new: RefineRequest, _ input: RefineInput, known: RefineAnswer?) {
        request = new.id
        let asking = Asking(
            runner: runner, tool: Self.tool, language: Self.shownLanguage)
        let model = RefineModel(
            input: input, action: known == nil ? Self.lastAction : .correct, known: known,
            asking: asking,
            // With the AI switch off, only spelling was checked, and nothing may be sent.
            offersAI: (SettingsStore.appGroup()?.load() ?? .defaults).aiRefine,
            remember: { Self.lastAction = $0 },
            replace: { [weak self] in self?.tell(.replace(id: new.id, text: $0)) })
        show(model, at: new.anchor)
    }

    private func show(_ model: RefineModel, at caret: CGRect?) {
        self.model?.close()
        panel?.close()
        showsFound = false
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

    /// Closes the panel, and quits unless the text is checked at every pause.
    private func quit() {
        if showsFound, let model { checker.refuse(model.untaken) }
        showsFound = false
        model?.close()
        panel?.close()
        if let request { tell(.closed(id: request)) }
        guard checks else {
            leave()
            return
        }
        (model, panel, request) = (nil, nil, nil)
        waitIdle(Self.checkStandby)
    }

    /// Quits once the copies an AI tool saved are deleted.
    private func leave() {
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

    private struct Checking: WritingAsking {
        let runner: AIRunner
        let tool: AITool?
        let language: RefineLanguage

        func correct(_ input: RefineInput) async throws(RefineError) -> RefineAnswer {
            try await runner.run(.correct, input, with: tool, notesIn: language, unfinished: true)
        }
        func next(_ input: RefineInput) async throws(RefineError) -> String? {
            try await runner.next(input, with: tool)
        }
        func prepare(_ count: Int) async {
            await runner.prepare(tool, count: count, standby: .seconds(checkStandby * 2))
        }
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
