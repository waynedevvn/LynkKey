import Foundation
import LynkKeyEngine

/// D4 "Ranh giới từ không tới bộ gõ": an app that runs Return or Tab itself (Zed sends keys
/// that carry a control character to its keymap first) puts whitespace between two keys the
/// input method typed at the caret, so the engine holds one word across it. A text read
/// Lynk Key already makes shows it; the word before the whitespace then ends as at a word end,
/// and the key goes on the letters after it, in one replacement (N3).
struct UnseenWordEnd {
    /// A key of the current word typed at the caret without a range, with the engine as it
    /// was before the key: where the word may be split.
    struct KeyAtCaret {
        var engineBefore: VietEngine
        var key: Unicode.Scalar
        /// What the key put at the caret.
        var typed: [UInt16]
    }

    /// From the first unit that changes through the caret: the word before the boundary as
    /// its end leaves it, the boundary written back unchanged, then the word after it.
    var range: NSRange
    var text: String
    /// The engine of the word after the boundary, the key applied.
    var engine: VietEngine
    /// What the key did to that word.
    var action: Action
    /// The engine of the word after the boundary before the key.
    var engineBeforeKey: VietEngine

    /// Keys at the caret kept: a split leaves at most a read's worth of units after it.
    static let keyLimit = InPlaceComposer.readLength

    /// The split that `read`, the text before the app's caret `caret`, shows; nil unless it
    /// is exactly: the word `word` held up to some key typed at the caret, units of
    /// whitespace the input method never typed (`caret` minus the followed caret), then the
    /// units of every key after that one, all typed since the app's last answer
    /// (`typedSinceAnswer`). `word`: the engine before `key`.
    static func find(
        read: [UInt16], caret: Int, followed: Int, word: VietEngine, key: Unicode.Scalar,
        keysAtCaret: [KeyAtCaret], typedSinceAnswer: [UInt16]
    ) -> UnseenWordEnd? {
        let unseen = caret - followed
        guard unseen > 0, word.lastShown != nil else { return nil }
        let wordUnits = units(word.shown)
        for after in 0...keysAtCaret.count {
            let keysAfter = keysAtCaret.suffix(after)
            let afterUnits = keysAfter.flatMap(\.typed)
            let held = keysAfter.first?.engineBefore ?? word
            guard held.lastShown != nil else { continue }
            let heldUnits = units(held.shown)
            let spanLength = heldUnits.count + unseen + afterUnits.count
            guard heldUnits + afterUnits == wordUnits,
                typedSinceAnswer.suffix(afterUnits.count).elementsEqual(afterUnits),
                read.count >= spanLength
            else { continue }
            let span = Array(read.suffix(spanLength))
            let gap = Array(span[heldUnits.count..<(heldUnits.count + unseen)])
            guard span.prefix(heldUnits.count).elementsEqual(heldUnits),
                span.suffix(afterUnits.count).elementsEqual(afterUnits),
                gap.allSatisfy(isWordEndSpace)
            else { continue }
            return split(
                span: span, held: held, heldUnits: heldUnits, gap: gap, keysAfter: Array(keysAfter),
                key: key, caret: caret)
        }
        return nil
    }

    /// Whitespace or a newline: what Return and Tab put in a text editor. Other characters
    /// reach the input method as keys, so they are not taken for a missed word end.
    static func isWordEndSpace(_ unit: UInt16) -> Bool {
        Unicode.Scalar(unit).map { CharacterSet.whitespacesAndNewlines.contains($0) } ?? false
    }

    private static func split(
        span: [UInt16], held: VietEngine, heldUnits: [UInt16], gap: [UInt16],
        keysAfter: [KeyAtCaret], key: Unicode.Scalar, caret: Int
    ) -> UnseenWordEnd? {
        var ending = held
        guard let heldEnd = applied(ending.endWord(), to: heldUnits, key: nil) else { return nil }
        // The keys after the boundary went in unchanged on a held word past valid (D30); a new
        // word gives them their own meaning ("too" → "tô").
        var next = VietEngine(options: held.options)
        for keyAfter in keysAfter { _ = next.handle(keyAfter.key) }
        guard keysAfter.isEmpty || next.lastShown != nil else { return nil }
        let engineBeforeKey = next
        let action = next.handle(key)
        guard let afterEnd = applied(action, to: units(engineBeforeKey.shown), key: key) else {
            return nil
        }
        let replacement = heldEnd + gap + afterEnd
        let kept = zip(span, replacement).prefix { $0 == $1 }.count
        return UnseenWordEnd(
            range: NSRange(location: caret - span.count + kept, length: span.count - kept),
            text: String(decoding: replacement[kept...], as: UTF16.self),
            engine: next, action: action, engineBeforeKey: engineBeforeKey)
    }

    /// `shown` after `action`; `key` is the character a pass-through adds. nil when the
    /// action deletes more than `shown`.
    private static func applied(_ action: Action, to shown: [UInt16], key: Unicode.Scalar?)
        -> [UInt16]?
    {
        switch action {
        case .passThrough:
            return shown + (key.map { Array(String(Character($0)).utf16) } ?? [])
        case .replace(let deleteCount, let insert):
            guard deleteCount <= shown.count else { return nil }
            return Array(shown.dropLast(deleteCount)) + Array(insert.description.utf16)
        }
    }

    private static func units(_ scalars: [Unicode.Scalar]) -> [UInt16] {
        Array(String(String.UnicodeScalarView(scalars)).utf16)
    }
}
