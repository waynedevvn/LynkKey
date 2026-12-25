import LynkKeyRefine
import LynkKeyShared
import LynkKeyWindowsCore

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// What the settings app asks of the shared core. Requests, replies and settings are JSON, so that
/// a new setting or action needs no new function.
public struct Service: Sendable {
    /// One piece of writing or reading help (D46, D47).
    struct Job: Decodable {
        /// One of `actions`, "translate" for the language `text` is not in, "ask", "reply" (`text` is
        /// the message) or "read".
        var action: String
        /// What the user typed for "ask" or "reply".
        var note: String?
        var text: String
        /// For "correct" without a service.
        var answers: WordListDictionary.Answers?
    }

    /// A look at what the user writes, at a pause (D46).
    struct Check: Decodable {
        struct Refused: Decodable {
            var before: String
            var after: String
        }

        var text: String
        var before: String
        var after: String
        /// In UTF-16 units of `text`.
        var caret: Int
        /// The app as the settings call it, and as the user does.
        var app: String
        var appName: String
        /// Of the dictionaries of Windows, about the words `unknown` gave.
        var answers: WordListDictionary.Answers
        /// Corrections the user does not want again.
        var refused: [Refused]
        /// Asks the AI service, where the user lets it read by itself.
        var usesService: Bool
    }

    struct Reply: Encodable, Equatable {
        /// What takes the place of the text, or the whole reading as plain text.
        var text: String?
        /// Of "correct": how many places were wrong.
        var changes: Int?
        /// What may be wanted next, as names of `actions`.
        var next: [String]?
        /// Of "otherWords".
        var words: [String]?
        /// Of "readerView".
        var view: [Line]?
        var reading: Read?
        var problem: RefineProblem?
    }

    struct Line: Encodable, Equatable {
        var name: String
        var meaning: String
        var price: String?
    }

    struct Read: Encodable, Equatable {
        /// A `Reading.Kind`.
        var kind: String
        var translation: String
        var points: [String]
        var items: [Line]
        var terms: [Line]
        /// Named by the sender; no name when the text does not tell.
        var messages: [Line]

        init(_ reading: Reading) {
            kind = reading.kind.rawValue
            translation = reading.translation
            points = reading.points
            items = reading.items.map { Line(name: $0.name, meaning: $0.meaning, price: $0.price) }
            terms = reading.terms.map { Line(name: $0.term, meaning: $0.meaning) }
            messages = reading.messages.map { Line(name: $0.from ?? "", meaning: $0.text) }
        }
    }

    /// `RefineOffer` for the menu of a text, as names of `actions`.
    struct Offer: Encodable, Equatable {
        var first: [String]
        var more: [String]
        var words: Int
        /// Has a line to type any request, which takes a service.
        var takesRequest: Bool
        /// A copied text can be answered or worked on.
        var replies: Bool
    }

    let keys: any KeyStoring
    let runner: AIRunner
    private let words: Task<WordListDictionary.Words?, Never>
    private let last = LastAnswer()

    /// A pause without a new word asks the service nothing again.
    private actor LastAnswer {
        private var kept: (text: String, answer: RefineAnswer)?
        func answer(to text: String) -> RefineAnswer? { kept?.text == text ? kept?.answer : nil }
        func keep(_ answer: RefineAnswer, to text: String) { kept = (text, answer) }
    }

    /// - Parameter phrases: the path of the word list whose phrases are asked about.
    init(keys: any KeyStoring, client: AIClient = AIClient(), phrases: String? = nil) {
        self.keys = keys
        let runner = AIRunner(client: client) {
            phrases.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }
                .map(PhraseBook.init(list:))
        }
        self.runner = runner
        words = Task.detached { await runner.book().map(WordListDictionary.Words.init) }
    }

    static func settings(_ json: String) -> LynkKeySettings {
        (try? JSONDecoder().decode(LynkKeySettings.self, from: Data(json.utf8))) ?? .defaults
    }

    static func json(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    static func options(_ settings: LynkKeySettings) -> PackedOptions {
        PackedOptions(
            engine: settings.engineOptions, marksTypedWords: settings.addMarksToTypedWords)
    }

    /// The names the app calls the actions by.
    static let actions: [(name: String, action: RefineAction)] = [
        ("correct", .correct), ("clarify", .clarify), ("natural", .natural),
        ("shorten", .shorten), ("formal", .formal), ("friendly", .friendly),
        ("expand", .expand), ("summarize", .summarize), ("keyPoints", .keyPoints),
        ("compose", .compose), ("otherWords", .otherWords), ("readerView", .readerView),
        ("english", .translate(.english)), ("vietnamese", .translate(.vietnamese)),
    ]

    static func names(_ wanted: [RefineAction]) -> [String] {
        wanted.compactMap { one in actions.first { $0.action == one }?.name }
    }

    static func action(_ job: Job) -> RefineAction? {
        switch job.action {
        case "translate": .defaultTranslation(of: job.text)
        case "ask": job.note.map(RefineAction.ask)
        case "reply": .reply(to: job.text, note: job.note ?? "")
        default: actions.first { $0.name == job.action }?.action
        }
    }

    /// Without a service only mistakes in spelling can be corrected, as there is no AI of the machine
    /// itself on Windows (D1).
    static func offer(
        _ text: String, isSelected: Bool = true, hasCopied: Bool = false, settings: LynkKeySettings
    ) -> Offer {
        let hasService = settings.aiService != nil
        let offer = RefineOffer(
            text: text, isSelected: isSelected, hasService: hasService, hasCopied: hasCopied)
        return Offer(
            first: names(offer.first), more: names(offer.more),
            words: offer.words, takesRequest: offer.takesRequest, replies: offer.replies)
    }

    /// `answer` to `action` for `text`, as the app shows it or puts it in place.
    static func reply(_ answer: String, to action: RefineAction, for text: String) -> Reply {
        switch action {
        case .otherWords:
            let words = answer.split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \t-•*\"“”.")) }
                .filter { !$0.isEmpty && $0 != text }
            return words.isEmpty
                ? Reply(problem: .failed) : Reply(words: Array(words.prefix(5)))
        case .readerView:
            guard let view = ReaderView(answer) else { return Reply(problem: .failed) }
            return Reply(view: view.parts.map { Line(name: $0.part.rawValue, meaning: $0.text) })
        case .reply: return Reply(text: answer)
        default:
            // `TextChanges` keeps the spaces around the original, which models drop.
            let new = TextChanges(from: text, to: answer).text
            return Reply(
                text: new,
                changes: action == .correct
                    ? TextChanges(from: new, to: text).mistakes.count : nil,
                next: names(RefineOffer.next(after: action)))
        }
    }

    func run(_ json: String, settings: LynkKeySettings) async -> Reply {
        guard let job = try? JSONDecoder().decode(Job.self, from: Data(json.utf8)) else {
            return Reply(problem: .failed)
        }
        guard let service = settings.aiService else {
            return await corrected(job, settings: settings) ?? Reply(problem: .noService)
        }
        let account = AIRunner.Account(service, keys: keys)
        do throws(RefineError) {
            if job.action == "read" {
                let reading = try await runner.read(
                    job.text, in: "", to: .toRead(job.text), with: account)
                return Reply(text: reading.plain, reading: Read(reading))
            }
            guard let action = Self.action(job) else { return Reply(problem: .failed) }
            // The message to answer goes with the action.
            let text = if case .reply = action { "" } else { job.text }
            let answer = try await runner.run(
                action, RefineInput(app: "", before: "", selection: text, after: ""),
                with: account,
                personal: Personal(
                    voice: settings.voice, ownWords: settings.ownWords, name: settings.chatName))
            return Self.reply(answer.text, to: action, for: job.text)
        } catch {
            return Reply(problem: error.problem(service.name))
        }
    }

    // MARK: - Spelling

    /// The words of `text` to ask the dictionaries of Windows about.
    func unknown(in text: String) async -> [String] {
        await words.value.map { WordListDictionary.unknown(in: text, $0) } ?? []
    }

    /// "Correct" by the dictionaries alone; nil for anything else.
    private func corrected(_ job: Job, settings: LynkKeySettings) async -> Reply? {
        guard job.action == "correct", let words = await words.value else { return nil }
        let dictionary = WordListDictionary(words, answers: job.answers ?? [:])
        let answer = SpellingCheck.answer(for: job.text, caret: nil, using: dictionary).text
        let text = Personal(ownWords: settings.ownWords).keepingOwnWords(of: job.text, in: answer)
        return Self.reply(text, to: .correct, for: job.text)
    }

    /// What is worth pointing out in the text being written; nil when it was not looked at: the
    /// user turned that off, or the service may not read it or did not answer.
    func mistakes(_ json: String, settings: LynkKeySettings) async -> [Mistake]? {
        guard let check = try? JSONDecoder().decode(Check.self, from: Data(json.utf8)),
            // One word may be the start of anything.
            check.text.split(whereSeparator: \.isWhitespace).count >= 2,
            let words = await words.value
        else { return nil }
        let dictionary = WordListDictionary(words, answers: check.answers)
        let answer: RefineAnswer
        if check.usesService {
            guard settings.checkGrammar, let service = settings.reader(in: check.app),
                let corrected = await correction(of: check, by: service, settings)
            else { return nil }
            answer = corrected
        } else {
            guard settings.checkSpelling else { return nil }
            answer = SpellingCheck.answer(for: check.text, caret: check.caret, using: dictionary)
        }
        let worthTelling = WorthTelling(
            caret: check.caret,
            misspelled: SpellingCheck.mistakes(in: check.text, using: dictionary).map(\.range),
            ownWords: settings.ownWords)
        return worthTelling.mistakes(in: check.text, corrected: answer.text).filter { mistake in
            !check.refused.contains { $0.before == mistake.before && $0.after == mistake.after }
        }
    }

    private func correction(
        of check: Check, by service: AIService, _ settings: LynkKeySettings
    ) async -> RefineAnswer? {
        if let known = await last.answer(to: check.text) { return known }
        let input = RefineInput(
            app: check.appName, before: check.before, selection: check.text, after: check.after)
        guard
            let answer = try? await runner.run(
                .correct, input, with: AIRunner.Account(service, keys: keys),
                personal: Personal(ownWords: settings.ownWords), unfinished: true)
        else { return nil }
        await last.keep(answer, to: check.text)
        return answer
    }
}
