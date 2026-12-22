import DauRefine
import DauShared
import Foundation
import Observation

/// What the panel needs from `AIRunner`; a fake in tests.
protocol RefineAsking: Sendable {
    func ask(_ action: RefineAction, _ input: RefineInput) async throws(RefineError) -> RefineAnswer
}

/// The panel's state for one request.
@MainActor
@Observable
final class RefineModel {
    enum Phase: Equatable {
        case working
        /// A corrected or rewritten text, change by change.
        case changes(TextChanges, note: String)
        case translation(String, note: String)
        case notice(RefineNotice)
        case failed(RefineError)
        /// The text in the app changed while the panel was open; the result can be copied.
        case textChanged(String)
    }

    private(set) var phase: Phase = .working
    private(set) var action: RefineAction

    @ObservationIgnored private let input: RefineInput?
    @ObservationIgnored private let asking: any RefineAsking
    @ObservationIgnored private let remember: (RefineAction) -> Void
    /// Sends the new text to the app.
    @ObservationIgnored private let replace: (String) -> Void
    @ObservationIgnored private var running: Task<Void, Never>?
    /// Tells the latest request from one whose answer comes late.
    @ObservationIgnored private var asked = 0
    @ObservationIgnored private var answers: [RefineAction: Phase] = [:]
    @ObservationIgnored private var sent: String?

    init(
        input: RefineInput, action: RefineAction, known: RefineAnswer? = nil,
        asking: any RefineAsking, offersAI: Bool = true,
        remember: @escaping (RefineAction) -> Void = { _ in },
        replace: @escaping (String) -> Void
    ) {
        self.input = input
        // The direction belongs to the text, not to the last use.
        if case .translate = action {
            self.action = .defaultTranslation(of: input.selection)
        } else {
            self.action = action
        }
        self.asking = offersAI ? asking : NoAsking()
        self.offersAI = offersAI
        self.remember = remember
        self.replace = replace
        if let known { answers[action] = Self.phase(for: known, action, input) }
        ask()
    }

    init(notice: RefineNotice) {
        input = nil
        offersAI = false
        action = .correct
        asking = NoAsking()
        remember = { _ in }
        replace = { _ in }
        phase = .notice(notice)
    }

    /// Whether the AI actions can be chosen: not without text, and not with the AI switch off.
    let offersAI: Bool

    /// The direction the Translate button uses.
    var translation: RefineAction {
        if case .translate = action { return action }
        return .defaultTranslation(of: input?.selection ?? "")
    }

    /// The text that would replace the original; nil when there is none or nothing changes.
    var result: String? {
        switch phase {
        case .changes(let changes, _): changes.text == input?.selection ? nil : changes.text
        case .translation(let text, _), .textChanged(let text): text
        case .working, .notice, .failed: nil
        }
    }

    var canReplace: Bool {
        if case .textChanged = phase { return false }
        return result != nil
    }

    func choose(_ new: RefineAction) {
        guard offersAI, new != action else { return }
        action = new
        remember(new)
        ask()
    }

    func retry() {
        answers[action] = nil
        ask()
    }

    func toggle(_ id: Int) {
        guard case .changes(var changes, let note) = phase else { return }
        changes.toggle(id)
        phase = .changes(changes, note: note)
        answers[action] = phase
    }

    /// Sends the text with the accepted changes, once.
    func accept() {
        guard canReplace, sent == nil, let result else { return }
        sent = result
        replace(result)
    }

    /// The app's answer to `accept`: false when its text had changed.
    func replaced(ok: Bool) {
        guard !ok, let sent else { return }
        phase = .textChanged(sent)
    }

    func close() {
        running?.cancel()
        asked += 1
    }

    /// Waits for the request being answered, if any. For tests.
    func settle() async { await running?.value }

    private func ask() {
        running?.cancel()
        asked += 1
        if let known = answers[action] {
            phase = known
            return
        }
        guard let input else { return }
        phase = .working
        let (number, action, asking) = (asked, action, asking)
        running = Task {
            let phase: Phase
            do throws(RefineError) {
                phase = Self.phase(for: try await asking.ask(action, input), action, input)
            } catch {
                phase = .failed(error)
            }
            guard number == asked else { return }
            self.phase = phase
            if case .failed = phase { return }
            answers[action] = phase
        }
    }

    private static func phase(
        for answer: RefineAnswer, _ action: RefineAction, _ input: RefineInput
    ) -> Phase {
        if case .translate = action { return .translation(answer.text, note: answer.note) }
        return .changes(
            TextChanges(from: input.selection, to: answer.text, reasons: answer.reasons),
            note: answer.note)
    }

    /// The corrections on show that were not sent to the app.
    var untaken: [TextChanges.Change] {
        guard case .changes(let changes, _) = answers[.correct] ?? phase else { return [] }
        return changes.changes.filter { sent == nil || !$0.accepted }
    }

    private struct NoAsking: RefineAsking {
        func ask(_: RefineAction, _: RefineInput) async throws(RefineError) -> RefineAnswer {
            throw .failed
        }
    }
}
