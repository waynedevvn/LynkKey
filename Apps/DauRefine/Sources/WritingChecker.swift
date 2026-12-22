import DauRefine
import DauShared
import Foundation

/// What the checker needs from `AIRunner`; a fake in tests.
protocol WritingAsking: Sendable {
    func correct(_ input: RefineInput) async throws(RefineError) -> RefineAnswer
    func next(_ input: RefineInput) async throws(RefineError) -> String?
    /// Has `count` tools ready for the next pause.
    func prepare(_ count: Int) async
}

/// Looks at the paragraph being written each time the user pauses (D46). Spelling is checked on
/// this Mac and told at once; the AI tool's answer, which covers spelling too, takes its place.
@MainActor
final class WritingChecker {
    private let send: (RefineMessage) -> Void
    private let grammarWait: Duration
    private var asked: (request: RefineRequest, input: RefineInput)?
    private var running: [Task<Void, Never>] = []
    /// The AI tool's last answer: a pause without a new word asks nothing again.
    private var last: (text: String, answer: RefineAnswer)?
    /// Changes the user saw and did not take, not offered again.
    private var refused: Set<String> = []

    /// - Parameter grammarWait: how much longer a pause must be for the AI tool to check.
    init(grammarWait: Duration = .milliseconds(500), send: @escaping (RefineMessage) -> Void) {
        self.grammarWait = grammarWait
        self.send = send
    }

    func check(
        _ request: RefineRequest, _ help: WritingHelp, app: String, asking: any WritingAsking
    ) {
        stop()
        let input = RefineInput(
            app: app, before: request.before, selection: request.selection, after: request.after)
        asked = (request, input)
        let tools = (help.grammar ? 1 : 0) + (help.next ? 1 : 0)
        if help.next {
            running.append(
                Task {
                    let words = try? await asking.next(input)
                    if let words, asked?.request.id == request.id {
                        send(.suggestion(id: request.id, text: words))
                    }
                    await asking.prepare(tools)
                })
        }
        if help.spelling {
            let caret = request.caret
            found(SpellingCheck.answer(for: request.selection, caret: caret), for: request)
        }
        guard help.grammar else { return }
        if let last, last.text == request.selection {
            found(last.answer, for: request)
            return
        }
        running.append(
            Task {
                try? await Task.sleep(for: grammarWait)
                if !Task.isCancelled, let answer = try? await asking.correct(input) {
                    last = (request.selection, answer)
                    if asked?.request.id == request.id { found(answer, for: request) }
                }
                await asking.prepare(tools)
            })
    }

    /// The user went on writing.
    func cancel(_ id: UUID) {
        guard asked?.request.id == id else { return }
        stop()
    }

    func refuse(_ mistake: Mistake) {
        refused.insert(Self.key(mistake.before, mistake.after))
    }

    /// Waits for the work under way. For tests.
    func settle() async { for task in running { await task.value } }

    private func stop() {
        for task in running { task.cancel() }
        running = []
        asked = nil
    }

    private func found(_ new: RefineAnswer, for request: RefineRequest) {
        let changes = TextChanges(from: request.selection, to: new.text, reasons: new.reasons)
        let end = request.selection.utf16.count
        let misspelled = SpellingCheck.mistakes(in: request.selection).map(\.range)
        send(
            .found(
                id: request.id,
                changes.mistakes.map { mistake in
                    var mistake = mistake
                    let place = NSRange(location: mistake.location, length: mistake.length)
                    mistake.isSpelling = misspelled.contains {
                        NSIntersectionRange($0, place).length > 0
                    }
                    return mistake
                }.filter { mistake in
                    // Words or a full stop added at the end: the user is still writing there. One
                    // mark for another, "." for "!", is taste.
                    let addsAtEnd =
                        mistake.location + mistake.length == end
                        && mistake.after.hasPrefix(mistake.before)
                    return !refused.contains(Self.key(mistake.before, mistake.after)) && !addsAtEnd
                        && !(Self.isMark(mistake.before) && Self.isMark(mistake.after))
                }))
    }

    private static func isMark(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy(\.isPunctuation)
    }

    private static func key(_ before: String, _ after: String) -> String {
        "\(before)\u{0}\(after)"
    }
}
