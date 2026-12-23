import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// A plain text document, cursor at the end: `selectedRange`, `text(in:)` and
/// `insertText` act on it.
final class PlainDocument: InPlaceClient {
    private(set) var units: [UInt16]
    private(set) var rangedInserts = 0
    private(set) var reads = 0

    init(_ text: String) { units = Array(text.utf16) }

    var text: String { String(decoding: units, as: UTF16.self) }

    func selectedRange() -> NSRange { NSRange(location: units.count, length: 0) }

    func text(in range: NSRange) -> String? {
        reads += 1
        guard range.location >= 0, range.length >= 0, range.location + range.length <= units.count
        else { return nil }
        return String(
            decoding: units[range.location..<(range.location + range.length)], as: UTF16.self)
    }

    func insertText(_ string: String, replacementRange: NSRange) {
        var range = NSRange(location: units.count, length: 0)
        if replacementRange.location != NSNotFound {
            rangedInserts += 1
            range = replacementRange
        }
        units.replaceSubrange(
            range.location..<(range.location + range.length), with: Array(string.utf16))
    }

    /// A wait (N3 "Ngoại lệ sau ⌫ chưa áp") moves this clock; nothing really sleeps.
    private(set) var waitClock: TimeInterval = 0
    func pause(_ seconds: TimeInterval) { waitClock += seconds }
}

@Suite("Adding marks on a decomposed (NFD) foreign word before the cursor (D20, exception b)")
struct DecomposedForeignWordTests {
    /// (text before the cursor, key): the key goes in unchanged, typed at the caret by the
    /// input method (N3), and the text before it is not rewritten.
    static let cases: [(String, Unicode.Scalar)] = [
        ("mai\u{302}tre", "s"),
        ("i\u{302}le", "s"),
        ("du\u{302}", "t"),
        ("hodiau\u{306}", "n"),
        ("u\u{306}", "s"),
    ]

    @Test("the key goes in as typed and the word read is left as it is", arguments: cases)
    func passes(_ text: String, _ key: Unicode.Scalar) {
        var engine = VietEngine(options: LynkKeySettings.defaults.engineOptions)
        var composer = InPlaceComposer()
        composer.addMarksEnabled = LynkKeySettings.defaults.addMarksToTypedWords
        #expect(composer.addMarksEnabled)  // D20 on (D15 default)
        let doc = PlainDocument(text)
        let outcome = composer.handle(.character(key), time: 1.0, engine: &engine, client: doc)
        #expect(outcome.consumed)
        #expect(outcome.kind == .seedPass)  // read, then D20 (b): the key joins the foreign word
        #expect(doc.reads == 1)
        #expect(doc.rangedInserts == 0)
        #expect(
            doc.text.unicodeScalars.elementsEqual((text + String(Character(key))).unicodeScalars))
    }
}
