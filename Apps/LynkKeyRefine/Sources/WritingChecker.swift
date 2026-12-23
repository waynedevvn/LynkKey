import Foundation
import LynkKeyRefine
import LynkKeyShared

/// What the checker needs from `AIRunner`; a fake in tests.
protocol WritingAsking: Sendable {
    func correct(_ input: RefineInput) async throws(RefineError) -> RefineAnswer
    func next(_ input: RefineInput) async throws(RefineError) -> String?
    func versions(_ input: RefineInput) async throws(RefineError) -> [String]
}

/// Looks at the paragraph being written each time the user pauses (D46). Spelling is checked on
/// this Mac and told at once; the AI's answer, which covers spelling too, takes its place.
@MainActor
final class WritingChecker {
    private let send: (RefineMessage) -> Void
    private let grammarWait: Duration
    private var asked: (request: RefineRequest, input: RefineInput)?
    private var running: [Task<Void, Never>] = []
    /// The AI's last answer: a pause without a new word asks nothing again.
    private var last: (text: String, answer: RefineAnswer)?
    /// The last versions: a key that writes nothing does not ask for them again.
    private var lastVersions: (text: String, versions: [String])?
    /// Changes the user saw and did not take, not offered again.
    private var refused: Set<String> = []

    /// - Parameter grammarWait: how much longer a pause must be for the AI to check.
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
        if help.next {
            running.append(
                Task {
                    let words = try? await asking.next(input)
                    if let words, asked?.request.id == request.id {
                        send(.suggestion(id: request.id, text: words))
                    }
                })
        }
        if help.versions {
            running.append(
                Task {
                    let known = lastVersions.flatMap {
                        $0.text == request.selection ? $0.versions : nil
                    }
                    let versions: [String]
                    if let known {
                        versions = known
                    } else {
                        versions = (try? await asking.versions(input)) ?? []
                        if !versions.isEmpty { lastVersions = (request.selection, versions) }
                    }
                    if !versions.isEmpty, asked?.request.id == request.id {
                        send(.versions(id: request.id, versions))
                    }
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
            })
    }

    /// The user went on writing.
    func cancel(_ id: UUID) {
        guard asked?.request.id == id else { return }
        stop()
    }

    /// The user's own words, which no dictionary has.
    var ownWords: [String] = []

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
        let changes = TextChanges(from: request.selection, to: new.text)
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
                    let isOwn = ownWords.contains {
                        $0.lowercased() == mistake.before.lowercased()
                    }
                    // A capital or a comma: nothing to stop the writer for. "Fix Mistakes" does them.
                    let place = NSRange(location: mistake.location, length: mistake.length)
                    let isTaste =
                        !mistake.isSpelling
                        && Self.words(mistake.before) == Self.words(mistake.after)
                    // The last word is still being written, and a word that ends a sentence
                    // softly is no mistake.
                    let isEnd =
                        !mistake.isSpelling && request.caret == end
                        && request.selection.dropFirstUnits(place.location + place.length)
                            .allSatisfy { !$0.isLetter }
                    let dropsParticle =
                        Self.words(mistake.before).count == 1
                        && Self.words(mistake.after).isEmpty
                        && Self.particles.contains(Self.words(mistake.before).joined())
                    let isStretched = Self.words(mistake.before).contains {
                        SpellingCheck.isStretched(String($0))
                    }
                    return !isOwn && !isStretched && !addsAtEnd && !isTaste && !isEnd
                        && !dropsParticle
                        && !refused.contains(Self.key(mistake.before, mistake.after))
                        && !(Self.isMark(mistake.before) && Self.isMark(mistake.after))
                }))
    }

    private static func isMark(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy(\.isPunctuation)
    }

    private static let particles: Set<String> = [
        "á", "à", "ạ", "nhé", "nha", "nhá", "nhỉ", "hen", "nè", "hả", "hở", "đó", "đấy", "mà",
        "luôn",
        "vậy", "thôi", "đi",
    ]

    /// Without capitals and marks; an apostrophe makes another word ("its", "it's").
    private static func words(_ text: String) -> [Substring] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber && !"'’-".contains($0) }
    }

    private static func key(_ before: String, _ after: String) -> String {
        "\(before)\u{0}\(after)"
    }
}

extension String {
    fileprivate func dropFirstUnits(_ count: Int) -> Substring {
        self[(String.Index(utf16Offset: count, in: self))...]
    }
}
