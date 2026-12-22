import AppKit
import DauRefine
import DauShared

/// Receives the input method's requests, runs the AI tool, and quits when nothing more comes.
@MainActor
final class RefineController {
    private let appGroup: String
    private let runner = AIRunner()
    private var port: RefinePort?
    private var asked: (id: UUID, task: Task<Void, Never>)?
    private var idle: Task<Void, Never>?
    private lazy var checker = WritingChecker { [weak self] in self?.tell($0) }

    /// How long the helper, and a tool started ahead, wait for the next request, in seconds.
    private static let standby = 180

    /// Nil when the port is taken: another helper is already there.
    init?(appGroup: String) {
        self.appGroup = appGroup
        port = RefinePort(name: RefinePort.helperName(appGroup: appGroup)) { [weak self] in
            self?.receive($0)
        }
        guard port != nil else { return nil }
        waitIdle()
    }

    private func receive(_ message: RefineMessage) {
        waitIdle()
        switch message {
        case .prepare:
            Task { await asking.prepare(1) }
        case .refine(let request, let action):
            refine(request, action)
        case .check(let request, let help):
            checker.check(request, help, app: Self.name(of: request.app), asking: asking)
        case .ignore(let mistake):
            checker.refuse(mistake)
        case .cancel(let id):
            checker.cancel(id)
            if asked?.id == id { asked?.task.cancel() }
        case .answer, .failed, .found, .suggestion:
            break
        }
    }

    private func refine(_ request: RefineRequest, _ action: RefineAction) {
        asked?.task.cancel()
        let (runner, asking) = (runner, asking)
        let input = RefineInput(
            app: Self.name(of: request.app), before: request.before, selection: request.selection,
            after: request.after)
        let task = Task {
            let message: RefineMessage
            do throws(RefineError) {
                let answer = try await runner.run(
                    action, input, with: asking.tool, notesIn: asking.language)
                message = Self.answer(answer, to: request, action)
            } catch .cancelled {
                return
            } catch {
                message = .failed(id: request.id, Self.problem(error))
            }
            tell(message)
            await asking.prepare(1)
        }
        asked = (request.id, task)
    }

    static func answer(
        _ answer: RefineAnswer, to request: RefineRequest, _ action: RefineAction
    ) -> RefineMessage {
        // `TextChanges` keeps the spaces around the original, which models drop.
        let new = TextChanges(from: request.selection, to: answer.text).text
        guard action == .correct else { return .answer(id: request.id, text: new, changes: []) }
        let reasons = answer.reasons.map {
            RefineAnswer.Reason(before: $0.after, after: $0.before, reason: $0.reason)
        }
        return .answer(
            id: request.id, text: new,
            changes: TextChanges(from: new, to: request.selection, reasons: reasons).mistakes)
    }

    private static func problem(_ error: RefineError) -> RefineProblem {
        switch error {
        case .noTool: .noTool
        case .signedOut(let tool): .signedOut(tool.name)
        case .timedOut, .cancelled, .failed: .failed
        }
    }

    private func waitIdle() {
        idle?.cancel()
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.standby))
            guard !Task.isCancelled else { return }
            self?.leave()
        }
    }

    /// Quits once the copies an AI tool saved are deleted.
    private func leave() {
        port?.close()
        port = nil
        Task {
            await runner.finishCleanup()
            await Task.detached { RefinePort.flush() }.value
            exit(0)
        }
    }

    private func tell(_ message: RefineMessage) {
        RefinePort.send(message, to: RefinePort.inputMethodName(appGroup: appGroup))
    }

    private static func name(of app: String) -> String {
        NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.localizedName
            ?? app
    }

    private var asking: Asking {
        let settings = SettingsStore.appGroup()?.load() ?? .defaults
        return Asking(
            runner: runner, tool: settings.aiTool.flatMap(AITool.init(rawValue:)),
            language: Bundle.main.preferredLocalizations.first == "vi" ? .vietnamese : .english)
    }

    private struct Asking: WritingAsking {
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
            // Outlasts the helper, so that `leave` ends the tool and waits for its folder to go.
            await runner.prepare(tool, count: count, standby: .seconds(standby * 2))
        }
    }
}
