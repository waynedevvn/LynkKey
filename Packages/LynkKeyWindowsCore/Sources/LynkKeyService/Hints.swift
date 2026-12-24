import LynkKeyRefine
import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The next words (D46) and other ways to say a chat message (D48), asked for when the user pauses.
/// No AI runs on the PC itself, so both ask the service, and only where the user let it read.
final class Hints: @unchecked Sendable {
    /// The paragraph the user paused in.
    struct Field: Decodable {
        /// The file name of the program in small letters, as the settings have it.
        var app: String
        /// The program for people.
        var name: String
        var text: String
        /// In UTF-16 units of `text`.
        var caret: Int
        var before: String
        var after: String
        /// Numbers the pauses: a request older than `end` or another request counts no more.
        var turn: Int
        /// What the window shows, for the conversation, and where the field is.
        var pieces: [Piece]?
        var frame: Frame?

        /// Nil when the window shows none.
        func conversation(user name: String) -> Conversation? {
            guard let frame, let pieces else { return nil }
            let talk = Conversation(
                pieces.map { .init($0.frame.rect, $0.text) }, above: frame.rect, user: name)
            return talk.lines.count > 1 ? talk : nil
        }
    }

    struct Frame: Decodable {
        var x: Double
        var y: Double
        var width: Double
        var height: Double

        var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
    }

    struct Piece: Decodable {
        var frame: Frame
        var text: String
    }

    enum Kind: String, Encodable {
        case next, versions
        /// Whether the service may read in this chat app is to be asked first.
        case question
    }

    struct Plan: Encodable, Equatable {
        var kind: Kind?
        /// Who is asked.
        var service: String?
    }

    enum End: String {
        case typed, refused, taken
    }

    private struct State {
        var rest = HintRest()
        var turn = 0
        var running: Task<[String], Never>?
        /// A key that writes nothing does not ask for the same versions again.
        var last: (text: String, versions: [String])?
    }

    private let lock = NSLock()
    private var state = State()

    private func change<T>(_ work: (inout State) -> T) -> T { lock.withLock { work(&state) } }

    /// Whether anything could be suggested in `app`; if not, its text need not be read.
    static func isWanted(in app: String, settings: LynkKeySettings) -> Bool {
        settings.asksAboutChat(in: app)
            || settings.reader(in: app) != nil
                && (settings.suggestNext || settings.suggestVersions && ChatApps.contains(app))
    }

    func plan(for field: Field, settings: LynkKeySettings) -> Plan {
        guard !Self.isBlank(field.text) else {
            // No key tells that a message was sent; the empty field does.
            if Self.isBlank(field.before + field.after) { change { $0.rest.sent() } }
            return Plan()
        }
        let isAtEnd =
            field.caret == field.text.utf16.count && field.after.first.map(\.isNewline) ?? true
        guard let service = settings.aiService?.name, change({ $0.rest.allows(field.text) }) else {
            return Plan()
        }
        if settings.asksAboutChat(in: field.app),
            WritingHelp(versions: true).fitting(field.text, isAtEnd: isAtEnd) != nil
        {
            return Plan(kind: .question, service: service)
        }
        guard settings.reader(in: field.app) != nil,
            let help = settings.writingHelp(in: field.app, suggests: true)?
                .fitting(field.text, isAtEnd: isAtEnd)
        else { return Plan() }
        return Plan(kind: help.versions ? .versions : help.next ? .next : nil, service: service)
    }

    /// The next words, alone, or the versions; empty when there is nothing good or a newer turn began.
    func texts(
        _ kind: Kind, for field: Field, settings: LynkKeySettings, keys: any KeyStoring,
        runner: AIRunner
    ) async -> [String] {
        guard let reader = settings.reader(in: field.app) else { return [] }
        return await texts(kind, for: field) {
            await Self.ask(kind, field, settings, .init(reader, keys: keys), runner)
        }
    }

    func texts(
        _ kind: Kind, for field: Field, asking ask: @escaping @Sendable () async -> [String]
    ) async -> [String] {
        if kind == .versions,
            let known = change({ $0.last?.text == field.text ? $0.last?.versions : nil })
        {
            return known
        }
        let task: Task<[String], Never>? = change { state in
            guard field.turn >= state.turn else { return nil }
            state.turn = field.turn
            state.running?.cancel()
            let task = Task { await ask() }
            state.running = task
            return task
        }
        guard let texts = await task?.value else { return [] }
        return change { state in
            guard state.turn == field.turn else { return [] }
            if kind == .versions, !texts.isEmpty { state.last = (field.text, texts) }
            return texts
        }
    }

    private static func ask(
        _ kind: Kind, _ field: Field, _ settings: LynkKeySettings, _ account: AIRunner.Account,
        _ runner: AIRunner
    ) async -> [String] {
        switch kind {
        case .question: return []
        case .next:
            let input = RefineInput(
                app: field.name, before: field.before, selection: field.text, after: field.after)
            let words = try? await runner.next(input, with: account)
            return words.map { [$0] } ?? []
        case .versions:
            let personal = Personal(
                voice: settings.voice, ownWords: settings.ownWords, name: settings.chatName)
            let versions = try? await runner.versions(
                of: field.text.trimmingCharacters(in: .whitespacesAndNewlines),
                in: field.conversation(user: settings.chatName), app: field.name, with: account,
                personal: personal)
            return versions ?? []
        }
    }

    /// The turns before `turn` are over; `text` is the message refused, or the version taken.
    func end(_ how: End, before turn: Int, text: String) {
        change { state in
            state.turn = max(state.turn, turn)
            state.running?.cancel()
            state.running = nil
            switch how {
            case .typed: break
            case .refused: state.rest.refuse(text)
            case .taken: state.rest.take(text)
            }
        }
    }

    /// Editors of web pages keep such characters in an empty field.
    private static func isBlank(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy {
            $0.properties.isWhitespace || ["\u{200B}", "\u{FEFF}", "\u{FFFC}"].contains($0)
        }
    }
}
