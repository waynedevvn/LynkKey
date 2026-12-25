import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Makes the requests about a text to an AI service. The text is in no file and no log.
public struct AIRunner: Sendable {
    /// Who is asked.
    public enum Account: Sendable {
        /// The AI of this Mac.
        case onDevice
        case service(AIService, key: String?)

        /// - Parameter keys: where the key of `service` is.
        public init(_ service: AIService, keys: any KeyStoring) {
            self = .service(service, key: keys.key(for: service))
        }

        /// Tells apart the answers kept.
        fileprivate var name: String {
            switch self {
            case .onDevice: ""
            case .service(let service, _): "\(service.address)\n\(service.model)"
            }
        }
    }

    private let client: AIClient
    private let known = Known()
    private let phrases: Task<PhraseBook?, Never>

    /// - Parameter phrases: reads the word list whose phrases the service is asked about; it runs
    ///   once, off the caller's thread.
    public init(
        client: AIClient = AIClient(), phrases: @escaping @Sendable () -> PhraseBook? = { nil }
    ) {
        self.client = client
        self.phrases = Task.detached(operation: phrases)
    }

    /// The word list; nil when there is none.
    public func book() async -> PhraseBook? { await phrases.value }

    /// - Parameter unfinished: the user is still writing the last sentence.
    public func run(
        _ action: RefineAction, _ input: RefineInput, with account: Account,
        personal: Personal = Personal(), unfinished: Bool = false
    ) async throws(RefineError) -> RefineAnswer {
        guard action == .correct else {
            // The AI of this Mac translates and rewrites too freely: it changed days and answered
            // questions it was to translate.
            let system = RefinePrompt.system(
                action, unfinished: unfinished, personal: personal)
            var input = input
            switch action {
            case .ask(let request): input.request = request
            case .reply(let message, let note):
                (input.message, input.request) = (message, note.isEmpty ? nil : note)
            default: break
            }
            let text = try await reply(system, input, account)
            return RefineAnswer(text: action.writes ? Placeholders.removed(from: text) : text)
        }
        let pieces = TextPieces.split(input.selection)
        guard pieces.count > 1 else {
            return RefineAnswer(
                text: personal.keepingOwnWords(
                    of: input.selection, in: try await corrected(input, account, unfinished)))
        }
        let texts = await withTaskGroup(
            of: (Int, Result<String, RefineError>).self,
            returning: [Result<String, RefineError>].self
        ) { group in
            for index in pieces.indices {
                group.addTask {
                    (index, await piece(index, of: pieces, input, account, unfinished))
                }
            }
            var all = [Result<String, RefineError>](
                repeating: .failure(.failed), count: pieces.count)
            for await (index, text) in group { all[index] = text }
            return all
        }
        var whole = ""
        for text in texts { whole += try text.get() }
        return RefineAnswer(text: personal.keepingOwnWords(of: input.selection, in: whole))
    }

    /// Corrects one piece with the others around it as context.
    private func piece(
        _ index: Int, of pieces: [String], _ input: RefineInput, _ account: Account,
        _ unfinished: Bool
    ) async -> Result<String, RefineError> {
        let isLast = unfinished && index == pieces.count - 1
        let text = pieces[index]
        guard text.contains(where: { !$0.isWhitespace }) else { return .success(text) }
        let key = "\(account.name)\u{0}\(isLast)\u{0}\(input.app)\u{0}\(text)"
        if let known = await known.text(for: key) { return .success(known) }
        let around = RefineInput(
            app: input.app,
            before: String((input.before + pieces[..<index].joined()).suffix(300)),
            selection: text,
            after: String((pieces[(index + 1)...].joined() + input.after).prefix(150)))
        do throws(RefineError) {
            let new = TextPieces.keepingOuterSpace(
                of: text, in: try await corrected(around, account, isLast))
            await known.keep(new, for: key)
            return .success(new)
        } catch {
            return .failure(error)
        }
    }

    /// The corrected selection. What the word list doubts is asked about at the same time, one
    /// question each: told of a doubt inside the main request, the AI takes nearly all of them.
    private func corrected(
        _ input: RefineInput, _ account: Account, _ unfinished: Bool
    ) async throws(RefineError) -> String {
        guard case .service = account else { return try await correctedHere(input, unfinished) }
        async let mistakes = mistakes(in: input.selection, account, unfinished)
        let answer = try await reply(
            RefinePrompt.system(.correct, unfinished: unfinished), input, account)
        return await PhraseDoubt.settle(mistakes, in: input.selection, answer: answer)
    }

    private func correctedHere(
        _ input: RefineInput, _ unfinished: Bool
    ) async throws(RefineError) -> String {
        let text = input.selection
        let answer = try await OnDeviceAI.ask(
            text, instructions: RefinePrompt.onDevice,
            examples: RefinePrompt.onDeviceExamples)
        // The model misses most set phrases, so what the word list doubts is taken as wrong.
        return PhraseDoubt.settle(
            await doubts(in: text, unfinished), in: text,
            answer: TextChanges(from: text, to: answer).careful)
    }

    private func doubts(in text: String, _ unfinished: Bool) async -> [PhraseDoubt] {
        guard let book = await phrases.value else { return [] }
        return book.doubts(in: text)
            // The last word may be half written.
            .filter { !unfinished || !text.hasSuffix($0.written) }
    }

    private func mistakes(
        in text: String, _ account: Account, _ unfinished: Bool
    ) async -> [PhraseDoubt] {
        guard case .service(let service, let key?) = account else { return [] }
        let doubts = await doubts(in: text, unfinished).prefix(Self.mostDoubts)
        guard !doubts.isEmpty else { return [] }
        let asking = Task {
            await withTaskGroup(of: PhraseDoubt?.self) { group in
                for doubt in doubts {
                    group.addTask {
                        let answer = try? await client.ask(
                            RefinePrompt.question(doubt, in: text), service, key: key)
                        return RefinePrompt.isMistake(answer) ? doubt : nil
                    }
                }
                return await group.reduce(into: [PhraseDoubt]()) {
                    if let doubt = $1 { $0.append(doubt) }
                }
            }
        }
        let timer = Task {
            try await Task.sleep(for: Self.doubtTimeout)
            asking.cancel()
        }
        defer { timer.cancel() }
        return await withTaskCancellationHandler {
            await asking.value
        } onCancel: {
            asking.cancel()
        }
    }

    private static let mostDoubts = 6
    /// The correction does not wait longer for the answers about doubts.
    private static let doubtTimeout = Duration.seconds(3)

    /// Corrected pieces, in memory only and gone with the process.
    private actor Known {
        private var texts: [String: String] = [:]
        private var order: [String] = []
        func text(for key: String) -> String? { texts[key] }
        func keep(_ text: String, for key: String) {
            if texts.updateValue(text, forKey: key) == nil { order.append(key) }
            if order.count > 300 { texts[order.removeFirst()] = nil }
        }
    }

    /// The words likely to come next at the caret, which is at the end of the selection; nil when
    /// there is no good guess.
    public func next(
        _ input: RefineInput, with account: Account
    ) async throws(RefineError) -> String? {
        guard let sentence = NextWords.sentence(endOf: input.selection) else { return nil }
        let reply =
            if case .onDevice = account {
                try await OnDeviceAI.ask(
                    sentence, instructions: NextWords.onDevice,
                    examples: NextWords.onDeviceExamples)
            } else {
                try await reply("\(NextWords.system)\nSENTENCE: \(sentence)", input, account)
            }
        return NextWords.added(by: reply, to: sentence)
    }

    /// Tells what a text someone else wrote says, in `language`.
    ///
    /// - Parameter app: the name of the app the text was in.
    public func read(
        _ text: String, in app: String, to language: RefineLanguage, with account: Account
    ) async throws(RefineError) -> Reading {
        let text = String(text.prefix(Reading.longest))
        guard case .service(let service, let key) = account else {
            return Reading(translation: try await MacTranslation.translate(text, to: language))
        }
        guard let key else { throw .wrongKey }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let input = try? encoder.encode(Reading.Input(app: app, text: text)) else {
            throw .failed
        }
        let answer = try await client.ask(
            "\(Reading.prompt(to: language))\nINPUT: \(String(decoding: input, as: UTF8.self))",
            service, key: key, isSteady: true)
        guard let reading = Reading(answer: answer) else { throw .failed }
        return reading
    }

    /// Other ways to say the message the user is writing.
    ///
    /// - Parameter conversation: what is above the field; nil when it is not known.
    public func versions(
        of draft: String, in conversation: Conversation?, app: String, with account: Account,
        personal: Personal = Personal()
    ) async throws(RefineError) -> [String] {
        // The AI of this Mac rewrites too freely (`run`).
        guard case .service(let service, let key) = account else { throw .noService }
        guard let key else { throw .wrongKey }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let input = Versions.Input(
            app: app, conversation: conversation?.script ?? "", draft: draft, name: personal.name)
        guard let data = try? encoder.encode(input) else { throw .failed }
        let answer = try await client.ask(
            """
            \(Versions.system)
            \(personal.prompt(for: .natural))INPUT: \(String(decoding: data, as: UTF8.self))
            """,
            service, key: key)
        return Versions.read(answer, of: draft)
    }

    private func reply(
        _ system: String, _ input: RefineInput, _ account: Account
    ) async throws(RefineError) -> String {
        guard case .service(let service, let key) = account else { throw .noService }
        guard let key else { throw .wrongKey }
        let text = (try? RefinePrompt.user(input)) ?? ""
        return try await client.ask("\(system)\nINPUT: \(text)", service, key: key)
    }

    /// Connects to the service or loads the model, so that the next request does not wait for it.
    /// Sends no text.
    public func prepare(_ account: Account) async {
        switch account {
        case .onDevice: OnDeviceAI.prepare()
        case .service(let service, let key?): await client.connect(service, key: key)
        case .service: break
        }
    }
}
