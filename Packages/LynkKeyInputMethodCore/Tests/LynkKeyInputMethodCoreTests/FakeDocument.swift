import Foundation

@testable import LynkKeyInputMethodCore

/// A text document seen through `IMKTextInput` with document access (TSMDocumentAccess),
/// cursor at the end unless moved. Records every call so the tests can check N3.
///
/// `lag` models an app that applies keys asynchronously (WebKit, Chromium, terminals):
/// for `lag` seconds after any edit, `selectedRange` and `text(in:)` still answer from
/// the document as it was before that edit. `staleText` makes only the text lag (the
/// selection is fresh), the case seen in Safari.
final class FakeDocument: InPlaceClient {
    enum Call: Equatable {
        case selectedRange
        case read(NSRange)
        case insert(String, NSRange?)
    }

    var text = ""
    var cursor: Int
    var calls: [Call] = []
    /// Answer `text(in:)` with nil (no document access for text).
    var noText = false
    /// Answer `selectedRange` with NSNotFound (no document access at all).
    var noAccess = false
    /// Answer `text(in:)` with this instead (odd client, D18).
    var oddText: String?
    /// Length of the selection ending at the cursor that `selectedRange` reports; text
    /// inserted at the caret replaces it.
    var selectionLength = 0
    /// Outside this range `text(in:)` is nil, as in Chromium, which shows the text near the caret.
    var window: Range<Int>?

    var lag: TimeInterval = 0
    var staleText = false
    private var lastEdit: TimeInterval = -.infinity
    private var previous: (text: String, cursor: Int, selectionLength: Int) = ("", 0, 0)
    /// Current time of the scripted session.
    var now: TimeInterval = 0

    init(_ text: String = "") {
        self.text = text
        cursor = text.utf16.count
    }

    private var stale: Bool { now - lastEdit < lag }

    /// The input method waits (N3 "Ngoại lệ sau ⌫ chưa áp"): the session clock moves on.
    func pause(_ seconds: TimeInterval) { now += seconds }
    var waitClock: TimeInterval { now }

    private func edit(_ body: () -> Void) {
        if !stale { previous = (text, cursor, selectionLength) }
        body()
        lastEdit = now
    }

    func selectedRange() -> NSRange {
        calls.append(.selectedRange)
        if noAccess { return NSRange(location: NSNotFound, length: NSNotFound) }
        let (end, length) =
            stale && !staleText
            ? (previous.cursor, previous.selectionLength) : (cursor, selectionLength)
        return NSRange(location: end - length, length: length)
    }

    func text(in range: NSRange) -> String? {
        calls.append(.read(range))
        if noText { return nil }
        if let oddText { return oddText }
        if let window, range.location < window.lowerBound || range.upperBound > window.upperBound {
            return nil
        }
        let source = stale ? previous.text : text
        let utf16 = Array(source.utf16)
        guard range.location >= 0, range.location + range.length <= utf16.count else { return nil }
        return String(
            decoding: utf16[range.location..<(range.location + range.length)], as: UTF16.self)
    }

    func insertText(_ string: String, replacementRange: NSRange) {
        let range: NSRange
        if replacementRange.location == NSNotFound {
            range = NSRange(location: cursor - selectionLength, length: selectionLength)
            calls.append(.insert(string, nil))
        } else {
            range = replacementRange
            calls.append(.insert(string, replacementRange))
        }
        edit {
            let ns = NSMutableString(string: text)
            ns.replaceCharacters(in: range, with: string)
            text = ns as String
            cursor = range.location + string.utf16.count
            selectionLength = 0
        }
    }

    /// macOS autocorrect (D4 "Giới hạn đã biết", D20 "Từ hệ thống vừa sửa"): right after a
    /// word-ending character, the app replaces the word before it with `word`, behind the
    /// input method's back. The cursor stays after the character.
    func autocorrect(to word: String) {
        let before = String(decoding: Array(text.utf16)[..<cursor], as: UTF16.self)
        let after = String(decoding: Array(text.utf16)[cursor...], as: UTF16.self)
        var head = before.unicodeScalars
        guard let ending = head.popLast() else { return }
        while let last = head.last, CharacterSet.alphanumerics.contains(last) { head.removeLast() }
        let corrected = String(head) + word + String(Character(ending))
        edit {
            text = corrected + after
            cursor = corrected.utf16.count
        }
    }

    /// What the app types for an end-word key (Return; "\t" for Tab).
    var endWordText = "\n"

    /// What the app does with a key the input method did not consume.
    func defaultAction(_ route: KeyRoute) {
        switch route {
        case .character(let c):
            insertText(
                String(Character(c)),
                replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
            calls.removeLast()
        case .backspace:
            guard cursor > 0 else { return }
            edit {
                let ns = NSMutableString(string: text)
                ns.deleteCharacters(in: NSRange(location: cursor - 1, length: 1))
                text = ns as String
                cursor -= 1
            }
        case .endWord:
            insertText(
                endWordText, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
            calls.removeLast()
        case .ignore, .move, .step:
            break
        }
    }
}
