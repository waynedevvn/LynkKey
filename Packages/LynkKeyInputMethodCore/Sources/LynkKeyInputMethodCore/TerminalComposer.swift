import Foundation
import LynkKeyEngine
import LynkKeyShared

/// Typing in a terminal that ignores replacement ranges (D43): the letters to change are erased
/// with DEL, which the program in the terminal obeys as it does the ⌫ key. Nothing is asked of
/// the client: such a terminal reports neither the caret nor the text.
public struct TerminalComposer {
    /// When the erasing text is sent. A terminal may drop text that begins with a control
    /// character while it handles a key (Ghostty; docs/internal/research/GhosttyInput.md).
    public enum Sending: String, Sendable {
        /// With the key, behind the key's own character: "o⌫⌫ô".
        case withKey
        /// The key's character goes in as typed, and the correction once the key is done.
        case afterKey
    }

    public struct Outcome: Equatable {
        public internal(set) var consumed: Bool
        /// Whether text was sent for this key.
        public internal(set) var sent: Bool
        /// `flush` is due once the terminal is done with the key.
        public internal(set) var flushDue = false
    }

    public var sending: Sending
    /// ⌫ back into an earlier word goes on with it, as D20 does where the app gives its text.
    public var readsBack = true

    /// The word as the terminal shows it, and as it should be. They differ only between a key
    /// and its `flush`.
    private(set) var shown: [Unicode.Scalar] = []
    private(set) var wanted: [Unicode.Scalar] = []

    /// What was typed on this line since Return, a shortcut or a key that moves the caret: the
    /// only text of a terminal the input method can know, for the refine panel (D46). In memory
    /// only, and forgotten with the line.
    private(set) var line: [Unicode.Scalar] = []
    static let lineLimit = 4_000

    static let erase: Unicode.Scalar = "\u{7F}"

    public init(sending: Sending = .withKey) { self.sending = sending }

    public mutating func handle(
        _ route: KeyRoute, endWordText: String?, engine: inout VietEngine,
        client: some MarkedTextClient
    ) -> Outcome {
        switch route {
        case .ignore, .move, .step:
            reset(engine: &engine)
            return Outcome(consumed: false, sent: false)
        case .backspace:
            erase(engine: &engine)
            return Outcome(consumed: false, sent: false, flushDue: shown != wanted)
        case .endWord:
            return endWord(endWordText, engine: &engine, client: client)
        case .character(let key):
            return character(key, engine: &engine, client: client)
        }
    }

    /// Keys that came while another one was being handled. They went to the terminal as typed, each
    /// with its own event; here the engine catches up, and one correction sets the text right. Only
    /// at the end: the later keys already stand behind the word a boundary ended.
    public mutating func absorb(
        _ routes: [KeyRoute], engine: inout VietEngine, client: some MarkedTextClient
    ) {
        for route in routes {
            switch route {
            case .character(let key):
                note(erased: 0, typed: [key])
                shown.append(key)
                if case .replace(let count, let insert) = engine.handle(key), count <= wanted.count
                {
                    wanted.removeLast(count)
                    wanted.append(contentsOf: insert)
                } else {
                    wanted.append(key)
                }
            case .backspace:
                erase(engine: &engine)
            case .ignore, .move, .step, .endWord:
                reset(engine: &engine)
            }
        }
        flush(engine: engine, client: client)
    }

    /// Sends the correction left by the keys since the last one; false when there is none.
    @discardableResult
    public mutating func flush(engine: VietEngine, client: some MarkedTextClient) -> Bool {
        defer { if !engine.isComposing { forget() } }
        guard shown != wanted else { return false }
        let common = zip(shown, wanted).prefix { $0 == $1 }.count
        // Behind a space of its own, as `Sending.withKey` behind the key.
        send([" "] + erasing(shown.count - common + 1) + wanted[common...], client)
        note(erased: shown.count - common, typed: wanted[common...])
        shown = wanted
        return true
    }

    /// Ends the word as it is shown.
    public mutating func reset(engine: inout VietEngine) {
        engine.reset()
        forget()
        line = []
    }

    /// ⌫, which the terminal obeys by itself. A correction of earlier words may still be waiting.
    private mutating func erase(engine: inout VietEngine) {
        engine.backspace()
        if !shown.isEmpty { shown.removeLast() }
        if !line.isEmpty { line.removeLast() }
        if !wanted.isEmpty { wanted.removeLast() }
        if !engine.isComposing { readBack(engine: &engine) }
    }

    /// Starts again from the word ⌫ has just reached, which the terminal does not give but `line`
    /// knows ("gi␣⌫f" → "gì"). One too long for the engine lets the next keys through as typed.
    private mutating func readBack(engine: inout VietEngine) {
        guard readsBack else { return }
        // `line` has the words as typed until the correction is sent.
        let word = Array(
            (wanted.isEmpty ? line : wanted).reversed()
                .prefix { !VietEngine.endsWord($0) && $0.value >= 0x20 }.reversed())
        guard !word.isEmpty else { return }
        if engine.seed(displayed: word) {
            if wanted.isEmpty { (shown, wanted) = (word, word) }
        } else {
            engine.seedOverflow(shown: word.count)
        }
    }

    // MARK: - The line (D46)

    /// Ends the word and gives the line, which stays known.
    public mutating func takeLine(engine: inout VietEngine) -> String {
        engine.reset()
        forget()
        return MarkedComposer.string(line)
    }

    /// Replaces the line; false, with nothing sent, when it is no longer `old`. The new text goes
    /// in as one line without control characters: a line break would run it as a command.
    public mutating func replaceLine(
        _ old: String, with new: String, engine: inout VietEngine, client: some MarkedTextClient
    ) -> Bool {
        guard !line.isEmpty, old.unicodeScalars.elementsEqual(line) else { return false }
        engine.reset()
        forget()
        // In parts, each behind a space of its own (`Sending.withKey`): a program may take one
        // long text for a paste and show the erase characters.
        var left = line.count
        while left > 0 {
            let count = min(left, Self.eraseStep)
            send([" "] + erasing(count + 1), client)
            left -= count
        }
        line = Self.safe(new)
        var rest = line[...]
        while !rest.isEmpty {
            send(Array(rest.prefix(Self.typeStep)), client)
            rest = rest.dropFirst(Self.typeStep)
        }
        return true
    }

    static let eraseStep = 20
    static let typeStep = 100

    /// `text` on one line: breaks and tabs become spaces, other control characters go.
    static func safe(_ text: String) -> [Unicode.Scalar] {
        var result: [Unicode.Scalar] = []
        for scalar in text.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control, .lineSeparator, .paragraphSeparator:
                if scalar.properties.isWhitespace, result.last != " " { result.append(" ") }
            default:
                result.append(scalar)
            }
        }
        while result.last == " " { result.removeLast() }
        return result
    }

    private mutating func note(erased count: Int, typed scalars: some Sequence<Unicode.Scalar>) {
        line.removeLast(min(count, line.count))
        line.append(contentsOf: scalars)
        if line.count > Self.lineLimit { line = [] }
    }

    private mutating func forget() {
        shown = []
        wanted = []
    }

    private mutating func character(
        _ key: Unicode.Scalar, engine: inout VietEngine, client: some MarkedTextClient
    ) -> Outcome {
        let action = engine.handle(key)
        switch sending {
        case .withKey:
            if case .replace(let count, let insert) = action, count <= wanted.count {
                send([key] + erasing(count + 1) + insert, client)
                note(erased: count, typed: insert)
                wanted.removeLast(count)
                wanted.append(contentsOf: insert)
            } else {
                send([key], client)
                note(erased: 0, typed: [key])
                wanted.append(key)
            }
            shown = wanted
            if !engine.isComposing { forget() }
            return Outcome(consumed: true, sent: true)
        case .afterKey:
            send([key], client)
            note(erased: 0, typed: [key])
            shown.append(key)
            if case .replace(let count, let insert) = action, count <= wanted.count {
                wanted.removeLast(count)
                wanted.append(contentsOf: insert)
            } else {
                wanted.append(key)
            }
            if shown == wanted, !engine.isComposing { forget() }
            return Outcome(consumed: true, sent: true, flushDue: shown != wanted)
        }
    }

    /// Return and Tab. A word to restore (D4) must be right before the shell reads the line, so
    /// the key goes in the same text; `text` is what the key types.
    private mutating func endWord(
        _ text: String?, engine: inout VietEngine, client: some MarkedTextClient
    ) -> Outcome {
        let action = engine.endWord()
        defer {
            forget()
            line = []
        }
        guard sending == .withKey, let text, case .replace(let count, let insert) = action,
            count <= wanted.count
        else { return Outcome(consumed: false, sent: false) }
        send([" "] + erasing(count + 1) + insert + Array(text.unicodeScalars), client)
        return Outcome(consumed: true, sent: true)
    }

    private func erasing(_ count: Int) -> [Unicode.Scalar] {
        Array(repeating: Self.erase, count: count)
    }

    private func send(_ scalars: [Unicode.Scalar], _ client: some MarkedTextClient) {
        client.insertText(
            MarkedComposer.string(scalars), replacementRange: MarkedComposer.notFound)
    }
}

/// Whether an app is typed in as a terminal (D43): one of the known terminals, unless the user
/// chose underline for it (D5).
public enum TerminalMode {
    /// Terminals that show the text of `insertText` and ignore its range: Ghostty (measured) and
    /// Rex, built on its engine.
    static let known: Set<String> = ["com.superlogical.rex", "com.mitchellh.ghostty"]

    /// Debug builds only: how to send, for measuring (`TerminalComposer.Sending`).
    public static let debugSendingKey = "LynkKeyDebugTerminalSending"

    /// `debugForced`: a sending is set for measuring, which also wins over a rule.
    public static func isOn(settings: LynkKeySettings, bundleID: String, debugForced: Bool = false)
        -> Bool
    {
        known.contains(bundleID)
            && (debugForced || settings.rule(for: bundleID)?.underline != true)
    }
}
