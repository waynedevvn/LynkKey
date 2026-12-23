import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// Keys → composer → `ScriptedClient`. The app's text is every `insertText` and every key
/// left to the app, applied in order (D11 "Vì sao"). A key answers from that text, on time,
/// unless the test gives the text the app answered from, the caret at its end, as logged.
struct LateSession {
    var engine = VietEngine(options: LynkKeySettings.defaults.engineOptions)
    var composer = InPlaceComposer()
    let client = ScriptedClient()
    private(set) var text: [UInt16]
    private(set) var caret: Int
    var interval: TimeInterval = 0.1
    private(set) var now: TimeInterval = 0
    private(set) var kinds: [PerfLog.Kind] = []
    private(set) var last = InPlaceComposer.Outcome()
    /// Keys with more than one call of a kind (N3).
    private(set) var overCalls = 0

    init(_ text: String = "") {
        self.text = Array(text.utf16)
        caret = self.text.count
    }

    var appText: String { String(decoding: text, as: UTF16.self) }

    mutating func type(_ keys: String, answeredFrom late: String? = nil) {
        for route in routes(keys) { key(route, answeredFrom: late) }
    }

    mutating func key(_ route: KeyRoute, answeredFrom late: String? = nil) {
        now += interval
        let before = late.map { Array($0.utf16) } ?? Array(text[..<caret])
        client.answer = (before.count, String(decoding: before, as: UTF16.self))
        let (selections, reads, inserts) = (client.selections, client.reads, client.inserts.count)
        last = composer.handle(route, time: now, engine: &engine, client: client)
        if client.selections - selections > 1 + last.allowedExtraAsks || client.reads - reads > 1
            || client.inserts.count - inserts > 1
        {
            overCalls += 1
        }
        kinds.append(last.kind)
        for insert in client.inserts[inserts...] { apply(insert.text, at: insert.range) }
        if leftToApp(route, last) { applyKey(route) }
    }

    /// ⌘ goes up with no key reaching the input method (`InPlaceComposer.unseenShortcut`);
    /// the app answers from `late` when given.
    mutating func commandUp(answeredFrom late: String? = nil) {
        now += interval
        let before = late.map { Array($0.utf16) } ?? Array(text[..<caret])
        client.answer = (before.count, String(decoding: before, as: UTF16.self))
        last = composer.unseenShortcut(time: now, engine: &engine, client: client)
        kinds.append(last.kind)
    }

    /// The app changes its text without the input method (autocorrect, smart dashes, ⌘A
    /// then typing), or a click IMK does not report moves the caret.
    mutating func appEdit(_ newText: String, caret newCaret: Int? = nil) {
        text = Array(newText.utf16)
        caret = newCaret ?? text.count
    }

    /// D11: every replacement ends at the caret the input method follows, which is the
    /// app's once it has applied everything.
    private mutating func apply(_ inserted: String, at range: NSRange) {
        let target = range.location == NSNotFound ? NSRange(location: caret, length: 0) : range
        guard target.location >= 0, target.location + target.length == caret else {
            Issue.record(
                "\(inserted.debugDescription) at \(range.location),\(range.length) does not end at the caret \(caret)"
            )
            return
        }
        let units = Array(inserted.utf16)
        text.replaceSubrange(target.location..<caret, with: units)
        caret = target.location + units.count
    }

    private mutating func applyKey(_ route: KeyRoute) {
        switch route {
        case .backspace where caret > 0:
            text.remove(at: caret - 1)
            caret -= 1
        case .endWord:
            apply("\n", at: NSRange(location: NSNotFound, length: 0))
        default:
            break
        }
    }
}
