import Foundation
import LynkKeyEngine

/// Ending the word when the app asks for a commit (D4).
extension InPlaceComposer {
    // MARK: - Commit asked by the app (D4 "Khi app đòi chốt từ")

    /// How long a commit request waits before the word ends. The same request comes when
    /// focus or the input source changes, and there `deactivateServer` follows within this
    /// time and resets the word. About twice the longest gap measured (Compatibility.md 5.13).
    public static let commitSettle: TimeInterval = 0.03

    /// What `endWordOnCommit` did.
    public enum CommitEnd: Equatable {
        /// No commit request was waiting: a key, click or reset ended the word first.
        case none
        /// The caret was right after the word: the word was restored.
        case restored
        /// Only whitespace the app typed stood between the word and the caret: the word and
        /// that whitespace were replaced by the restored word and the same whitespace.
        case restoredBeforeWhitespace
        /// The word ended without a restore.
        case reset
    }

    /// The app asked to end the word (`commitComposition`) with no key reaching the input
    /// method. True when the word would change at a word end (D4): the caller then calls
    /// `endWordOnCommit` after `commitSettle`, and any key, click or reset before that ends
    /// the word without a restore. False: the word was reset now.
    public mutating func commitRequested(engine: inout VietEngine) -> Bool {
        guard wordChangesAtEnd(engine), tracker.coordinates == .document,
            field.classification != .selectsThenTypes
        else {
            reset(engine: &engine)
            return false
        }
        commitPending = true
        return true
    }

    /// Ends the word a commit request left waiting, as at a word boundary when the caret is
    /// still right after the word or only whitespace follows it, else without a restore.
    /// One `selectedRange`, at most one read and one `insertText` (N3).
    public mutating func endWordOnCommit(engine: inout VietEngine, client: some InPlaceClient)
        -> CommitEnd
    {
        guard commitPending else { return .none }
        defer { reset(engine: &engine) }
        let shown = engine.shown
        guard case .replace(let deleteCount, let insert) = engine.endWord(),
            let caret = tracker.predictedCaret ?? tracker.followed.caret,
            caret >= shown.count, shown.count >= deleteCount
        else { return .reset }
        let answer = currentAnswer(of: client)
        let range = NSRange(location: caret - deleteCount, length: deleteCount)
        if answer == NSRange(location: caret, length: 0) {
            client.insertText(insert.description, replacementRange: range)
            return .restored
        }
        guard
            let whitespace = whitespaceTyped(
                after: shown, endingAt: caret, answer: answer, client: client)
        else {
            return .reset
        }
        client.insertText(
            insert.description + whitespace,
            replacementRange: NSRange(
                location: range.location, length: deleteCount + whitespace.utf16.count))
        return .restoredBeforeWhitespace
    }

    /// A word end would replace letters of the engine's word (D4).
    private func wordChangesAtEnd(_ engine: VietEngine) -> Bool {
        guard engine.isComposing, engine.lastShown != nil else { return false }
        var ending = engine
        if case .replace(let deleteCount, _) = ending.endWord() { return deleteCount > 0 }
        return false
    }

    /// The whitespace between `word`, ending at `caret`, and the app's `answer` after it, read
    /// once with the word: the app ran the key it kept (Tab) after asking for the commit.
    /// nil when the answer is not a caret past `caret`, or the text read is not `word` then
    /// spaces, tabs or line breaks.
    private mutating func whitespaceTyped(
        after word: [Unicode.Scalar], endingAt caret: Int, answer: NSRange,
        client: some InPlaceClient
    ) -> String? {
        guard !readUnavailable, answer.length == 0, answer.location != NSNotFound,
            answer.location > caret,
            answer.location - caret <= Self.readLength
        else { return nil }
        let start = caret - word.count
        let length = answer.location - start
        guard let read = client.text(in: NSRange(location: start, length: length)) else {
            readFailed()
            return nil
        }
        readGaveText()
        let units = Array(read.utf16)
        guard units.count == length else { return nil }
        let gap = units[word.count...]
        guard gap.allSatisfy(Self.isTypedWhitespace),
            String(decoding: units[..<word.count], as: UTF16.self)
                .precomposedStringWithCanonicalMapping
                == String(String.UnicodeScalarView(word))
        else { return nil }
        return String(decoding: gap, as: UTF16.self)
    }

    /// Space, tab and line breaks: what Tab or Return types, auto-indent included.
    static func isTypedWhitespace(_ unit: UInt16) -> Bool {
        unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D
    }
}
