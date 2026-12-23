import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// A shell's line in a terminal: DEL erases, everything else is added. Any range asked for is
/// ignored, as in Ghostty.
private final class FakeTerminal: MarkedTextClient {
    var line = ""
    var sent: [String] = []
    func insertText(_ text: String, replacementRange: NSRange) {
        sent.append(text)
        receive(text)
    }
    func receive(_ text: String) {
        for scalar in text.unicodeScalars {
            if scalar == "\u{7F}" {
                if !line.isEmpty { line.unicodeScalars.removeLast() }
            } else {
                line.unicodeScalars.append(scalar)
            }
        }
    }
    func setMarkedText(_: String, selectionRange: NSRange, replacementRange: NSRange) {
        Issue.record("marked text")
    }
}

@Suite("Typing in a terminal that ignores replacement ranges (D43)")
struct TerminalComposerTests {
    /// Types `keys` ("⌫", "↩" and "→" are those keys). `burst`: corrections wait for the last key.
    private func type(
        _ keys: String, _ sending: TerminalComposer.Sending, burst: Bool = false,
        options: EngineOptions = EngineOptions()
    ) -> FakeTerminal {
        let terminal = FakeTerminal()
        var engine = VietEngine(options: options)
        var composer = TerminalComposer(sending: sending)
        for key in keys.unicodeScalars {
            let route: KeyRoute
            switch key {
            case "⌫": route = .backspace
            case "↩": route = .endWord
            case "→": route = .step(1)
            default: route = .character(key)
            }
            let outcome = composer.handle(
                route, endWordText: "\r", engine: &engine, client: terminal)
            if !outcome.consumed {
                if key == "⌫" { terminal.receive("\u{7F}") }
                if key == "↩" { terminal.receive("\r") }
            }
            if outcome.flushDue, !burst { composer.flush(engine: engine, client: terminal) }
        }
        composer.flush(engine: engine, client: terminal)
        return terminal
    }

    static let cases: [(String, String)] = [
        ("tieengs vieetj", "tiếng việt"), ("toois ddi hocj ", "tối đi học "),
        ("chuaw", "chưa"), ("nguwowif", "người"), ("git status ", "git status "),
        ("ls -la ", "ls -la "), ("tooi⌫s ", "tố "), ("dduowngf⌫⌫", "đườ"),
        ("khoong. ", "không. "), ("a→as", "aá"),
        // ⌫ back into an earlier word (D20, from what was typed on the line).
        ("cais gi ⌫f", "cái gì"), ("cais gi f⌫⌫f nhir", "cái gì nhỉ"), ("hoc ⌫j ", "học "),
        ("khoongf ⌫⌫⌫⌫oongs ", "khống "), ("nguoi, ⌫⌫wf ", "người "), ("gi  ⌫⌫f ", "gì "),
        ("git status ⌫s ", "git statuss "), ("permissions ⌫⌫⌫ns ", "permissions "),
        ("windows ⌫⌫s ", "windows "), ("a→ ⌫s", "as"),
    ]

    @Test("the shell's line, one key at a time", arguments: cases)
    func typed(keys: String, line: String) {
        #expect(type(keys, .withKey).line == line)
        #expect(type(keys, .afterKey).line == line)
    }

    @Test(
        "keys that come before the correction was sent",
        arguments: cases.filter { !$0.0.contains("→") })
    func burst(keys: String, line: String) {
        #expect(type(keys, .afterKey, burst: true).line == line)
    }

    @Test("Return after a word to restore: the command is right before the shell reads it (D4)")
    func returnKey() {
        #expect(type("git status↩", .withKey).line == "git status\r")
        #expect(type("vieetj↩", .withKey).line == "việt\r")
        #expect(type("ls↩", .withKey).line == "ls\r")
    }

    @Test("with the key: no text begins with a control character, which Ghostty drops")
    func neverControlFirst() {
        for (keys, _) in Self.cases + [("git status↩", "")] {
            for text in type(keys, .withKey).sent {
                #expect(
                    text.unicodeScalars.first.map { $0.value >= 0x20 && $0.value != 0x7F } == true)
            }
        }
        #expect(type("too", .withKey).sent == ["t", "o", "o\u{7F}\u{7F}ô"])
    }

    @Test("known terminals, unless the user has a rule")
    func mode() {
        var settings = LynkKeySettings.defaults
        #expect(TerminalMode.isOn(settings: settings, bundleID: "com.superlogical.rex"))
        #expect(!TerminalMode.isOn(settings: settings, bundleID: "com.apple.TextEdit"))
        #expect(!TerminalMode.isOn(settings: settings, bundleID: ""))
        settings.upsert(AppRule(bundleID: "com.superlogical.rex", underline: true))
        #expect(!TerminalMode.isOn(settings: settings, bundleID: "com.superlogical.rex"))
    }
}

@Suite("Refining the line typed in a terminal (D46)")
struct TerminalLineTests {
    private struct Session {
        let terminal = FakeTerminal()
        var engine = VietEngine()
        var composer = TerminalComposer()

        mutating func type(_ keys: String) {
            for key in keys.unicodeScalars {
                let route: KeyRoute =
                    switch key {
                    case "⌫": .backspace
                    case "↩": .endWord
                    case "→": .step(1)
                    default: .character(key)
                    }
                let outcome = composer.handle(
                    route, endWordText: "\r", engine: &engine, client: terminal)
                if !outcome.consumed, key == "⌫" { terminal.receive("\u{7F}") }
                if !outcome.consumed, key == "↩" { terminal.receive("\r") }
            }
        }
        mutating func line() -> String { composer.takeLine(engine: &engine) }
        mutating func replace(_ old: String, _ new: String) -> Bool {
            composer.replaceLine(old, with: new, engine: &engine, client: terminal)
        }
    }

    @Test("the line is what the terminal shows, the word being typed included")
    func line() {
        var session = Session()
        session.type("ddax cos theer dungf git status roofi⌫i")
        do {
            let line = session.line()
            #expect(line == session.terminal.line)
        }
        #expect(session.terminal.line == "đã có thể dùng git status rồi")
    }

    @Test("Return, a moved caret and a click start a new line")
    func newLine() {
        var session = Session()
        session.type("mootj↩hai")
        do {
            let line = session.line()
            #expect(line == "hai")
        }
        session.type("→ba")
        do {
            let line = session.line()
            #expect(line == "ba")
        }
        session.composer.reset(engine: &session.engine)
        do {
            let line = session.line()
            #expect(line == "")
        }
    }

    @Test("replaced whole, and typing goes on after it")
    func replace() {
        var session = Session()
        let words = String(repeating: "em gữi file ", count: 12)
        session.type("$ " + words.replacing("ữ", with: "uwx"))
        let line = session.line()
        #expect(line == "$ " + words)
        do {
            let replaced = session.replace(line, "Em gửi file 👋.")
            #expect(replaced)
        }
        #expect(session.terminal.line == "Em gửi file 👋.")
        session.type(" nhes")
        #expect(session.terminal.line == "Em gửi file 👋. nhé")
        do {
            let line = session.line()
            #expect(line == "Em gửi file 👋. nhé")
        }
    }

    @Test("a line that changed meanwhile is left alone")
    func changed() {
        var session = Session()
        session.type("mootj")
        let line = session.line()
        session.type(" hai")
        do {
            let replaced = session.replace(line, "x")
            #expect(!replaced)
        }
        #expect(session.terminal.line == "một hai")
    }

    @Test("an answer never runs a command or sends a control sequence")
    func safe() {
        var session = Session()
        session.type("xoas")
        let line = session.line()
        do {
            let replaced = session.replace(
                line, "xoá\r\nrm -rf x\n\u{1B}[2J\u{3}\u{9B}\u{2028}ok\n")
            #expect(replaced)
        }
        #expect(session.terminal.line == "xoá rm -rf x [2J ok")
        for text in session.terminal.sent.suffix(3) {
            #expect(!text.unicodeScalars.contains("\n") && !text.unicodeScalars.contains("\r"))
        }
    }
}

/// `FakeTerminal` as the client of a session; `duringInsert` is typed from inside `insertText`,
/// as a terminal that handles the next key before the call returns.
private final class BusyTerminal: InPlaceClient, MarkedTextClient {
    let terminal = FakeTerminal()
    var duringInsert: [() -> Void] = []
    func insertText(_ text: String, replacementRange: NSRange) {
        terminal.insertText(text, replacementRange: replacementRange)
        if !duringInsert.isEmpty { duringInsert.removeFirst()() }
    }
    func setMarkedText(_: String, selectionRange: NSRange, replacementRange: NSRange) {}
    func selectedRange() -> NSRange { NSRange(location: 0, length: 0) }
    func text(in range: NSRange) -> String? { nil }
    func pause(_ seconds: TimeInterval) {}
    var waitClock: TimeInterval { 0 }
}

private final class TerminalHost: TypingSessionHost {
    private(set) var session: TypingSession<TerminalHost>!
    let client = BusyTerminal()
    init() {
        session = TypingSession(host: self, options: LynkKeySettings.defaults.engineOptions)
        session.apply(.defaults, underline: false, terminal: true)
    }
    func makeClient(_ sender: Any?) -> BusyTerminal? { client }
    var sessionSender: Any? { client }
    func after(_ wait: TypingSessionWait, _ body: @escaping () -> Void) {}
    func note(_ event: StaticString) {}
    func heldKeysTyped(_: InPlaceComposer.Outcome, into: BusyTerminal, start: UInt64) {}

    func key(_ scalar: Unicode.Scalar) {
        let route: KeyRoute = scalar == "⌫" ? .backspace : .character(scalar)
        let consumed =
            session.reentry.key {
                session.handle(route, withCommand: false, time: 0, client: client, sender: client)
                    .consumed
            } ?? session.keyWhileBusy(route, sender: client)
        if !consumed { client.terminal.receive("\u{7F}") }
    }

    /// Types `keys`; those at `nested` come while the key before them is being sent.
    func type(_ keys: String, nested: Set<Int>) -> String {
        let all = Array(keys.unicodeScalars)
        var i = 0
        while i < all.count {
            var end = i + 1
            while end < all.count, nested.contains(end) { end += 1 }
            let burst = Array(all[(i + 1)..<end])
            // ⌫ sends nothing itself, so nothing can come during it.
            if all[i] == "⌫" {
                key(all[i])
                i += 1
                continue
            }
            client.duringInsert = burst.isEmpty ? [] : [{ for key in burst { self.key(key) } }]
            key(all[i])
            i = end
        }
        return client.terminal.line
    }
}

@Suite("Fast typing in a terminal")
struct TerminalBusyKeyTests {
    @Test("the key that makes the mark comes while the one before is being sent")
    func oneKey() {
        #expect(TerminalHost().type("toio ", nested: [3]) == "tôi ")
        #expect(TerminalHost().type("tooi ", nested: [2]) == "tôi ")
        #expect(TerminalHost().type("vieetj ", nested: [5, 6]) == "việt ")
    }

    @Test("any keys of a sentence may come early, and the line is known all the same")
    func anyKeys() {
        var random = SystemRandomNumberGenerator()
        let sentences = [
            ("toi ko gox ddc chuwx tooi nhanh ", "toi ko gõ đc chữ tôi nhanh "),
            ("xif dzachs, git status roofi⌫⌫i ", "xì dzách, git status ri "),
            ("dduwowcj address windows tieengs vieetj ", "được address windows tiếng việt "),
        ]
        for (keys, line) in sentences {
            for _ in 0..<300 {
                let nested = Set(
                    (1..<keys.unicodeScalars.count).filter { _ in
                        Int.random(in: 0..<3, using: &random) == 0
                    })
                let host = TerminalHost()
                let shown = host.type(keys, nested: nested)
                #expect(shown == line, "\(nested.sorted())")
                let known = host.session.terminalLine()
                #expect(known == line)
            }
        }
    }
}
