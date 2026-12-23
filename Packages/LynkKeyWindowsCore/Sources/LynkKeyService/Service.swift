import Foundation
import LynkKeyRefine
import LynkKeyShared
import LynkKeyWindowsCore

/// What the settings app asks of the shared core. Requests, replies and settings are JSON, so that
/// a new setting or action needs no new function.
public struct Service: Sendable {
    /// One piece of writing or reading help (D46, D47).
    struct Job: Decodable {
        /// "correct", "clarify", "natural", "shorten", "formal", "friendly", "expand",
        /// "summarize", "keyPoints", "compose", "ask", "translate" or "read".
        var action: String
        /// What the user typed for "ask".
        var note: String?
        var text: String
    }

    struct Reply: Encodable, Equatable {
        var text: String?
        /// Of "read".
        var points: [String]?
        var terms: [String]?
        var problem: RefineProblem?
    }

    let keys: any KeyStoring
    let runner: AIRunner

    /// - Parameter phrases: the path of the word list whose phrases are asked about.
    init(keys: any KeyStoring, client: AIClient = AIClient(), phrases: String? = nil) {
        self.keys = keys
        runner = AIRunner(client: client) {
            phrases.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }
                .map(PhraseBook.init(list:))
        }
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

    static func action(_ job: Job) -> RefineAction? {
        switch job.action {
        case "correct": .correct
        case "clarify": .clarify
        case "natural": .natural
        case "shorten": .shorten
        case "formal": .formal
        case "friendly": .friendly
        case "expand": .expand
        case "summarize": .summarize
        case "keyPoints": .keyPoints
        case "compose": .compose
        case "translate": .defaultTranslation(of: job.text)
        case "ask": job.note.map(RefineAction.ask)
        default: nil
        }
    }

    func run(_ json: String, settings: LynkKeySettings) async -> Reply {
        guard let job = try? JSONDecoder().decode(Job.self, from: Data(json.utf8)) else {
            return Reply(problem: .failed)
        }
        // There is no AI of the machine itself on Windows (D1).
        guard let service = settings.aiService else { return Reply(problem: .noService) }
        let account = AIRunner.Account(service, keys: keys)
        do throws(RefineError) {
            if job.action == "read" {
                let reading = try await runner.read(
                    job.text, in: "", to: .toRead(job.text), with: account)
                return Reply(
                    text: reading.plain, points: reading.points,
                    terms: reading.terms.map { "\($0.term): \($0.meaning)" })
            }
            guard let action = Self.action(job) else { return Reply(problem: .failed) }
            let answer = try await runner.run(
                action, RefineInput(app: "", before: "", selection: job.text, after: ""),
                with: account,
                personal: Personal(
                    voice: settings.voice, ownWords: settings.ownWords, name: settings.chatName))
            return Reply(text: answer.text)
        } catch {
            return Reply(problem: error.problem(service.name))
        }
    }
}
