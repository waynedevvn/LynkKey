import Foundation
import LynkKeyEngine

/// Where a replacement goes: at the answer of the app, or at the followed caret (D11).
extension InPlaceComposer {
    /// Applies `.replace` with exactly one `insertText` (N3), asking `selectedRange` unless
    /// this key already did (`selection`). `word`: the engine's word before this key, when
    /// the answer may be checked for a late app (`replaceIfLate`); `keyOnWord`: the engine
    /// before this key and the key, when the word may span an unseen word end.
    mutating func replace(
        deleteCount: Int, insert: TextBuffer, selection known: NSRange?,
        client: some InPlaceClient, word: [Unicode.Scalar]? = nil,
        keyOnWord: (engine: VietEngine, key: Unicode.Scalar)? = nil
    ) -> Outcome {
        if deleteCount == 0 {
            insertAtCursor(insert, client: client)
            return Outcome(consumed: true, kind: .insert)
        }
        // Engine letters are BMP scalars, so deleteCount scalars are deleteCount UTF-16
        // units, also for a word seeded from decomposed text.
        let selection = known ?? lockedCheckSelection ?? askSelection(client: client)
        if !readProvedLate, let followed = tracker.followed.caret,
            selection == NSRange(location: followed, length: 0)
        {
            tracker.answeredOnTime()
            if tracker.coordinates == .heldText { keyHeld.answer = .now }
        }
        let text = insert.description
        var attempt = Attempt(
            deleteCount: deleteCount, selection: selection, predictedCaret: tracker.predictedCaret,
            followedCaret: tracker.followed.caret, inHeldText: tracker.coordinates == .heldText,
            insertedLength: text.utf16.count)
        #if DEBUG
            attempt.noteHistory(tracker.followed)
        #endif
        if let word,
            let late = replaceIfLate(
                deleteCount: deleteCount, text: text, selection: selection,
                word: word, keyOnWord: keyOnWord, attempt: &attempt, client: client)
        {
            return late
        }
        return replaceAtAnswer(
            selection, deleteCount: deleteCount, text: text, attempt: attempt, client: client)
    }

    /// D11 "App trả lời chậm": when the answer is not the followed caret, one read at the
    /// answer (N3) may show the app has not applied the latest edits yet; the key then
    /// replaces at the followed caret, which the app reaches as it applies everything in
    /// order. The same read may show the client holds only the word before the caret
    /// (`CursorTracker.heldTextShown`), or a word end the input method never saw
    /// (`UnseenWordEnd`). nil: the answer stands.
    private mutating func replaceIfLate(
        deleteCount: Int, text: String, selection: NSRange, word: [Unicode.Scalar],
        keyOnWord: (engine: VietEngine, key: Unicode.Scalar)?,
        attempt: inout Attempt, client: some InPlaceClient
    ) -> Outcome? {
        guard !readUnavailable, let followed = tracker.followed.caret, followed >= deleteCount,
            selection.length == 0, selection.location != NSNotFound, selection.location >= 0,
            selection.location != followed
        else { return nil }
        let read =
            lateRead?.location == selection.location
            ? lateRead?.text : readBefore(selection.location, client: client)
        lateRead = (selection.location, read)
        #if DEBUG
            attempt.proofTail = tracker.followed.typedBeforeCaret.count
            attempt.proofEdits = tracker.followed.edits.count
            attempt.proofBurst = tracker.lateness.editsInBurst
        #endif
        guard let read else { return nil }
        let units = Array(read.utf16)
        #if DEBUG
            attempt.proofRead = units.count
            attempt.proofWordAtAnswer = Self.word(in: units) == word ? 1 : 0
            attempt.noteReadTail(units, typed: tracker.followed.typedBeforeCaret)
        #endif
        if tracker.isStillProvedLate(selection, read: units) {
            return replaceAtFollowed(
                followed, deleteCount: deleteCount, text: text, kind: .lateSame,
                attempt: attempt, client: client)
        }
        let proof = tracker.prove(
            units, at: selection, inWord: true, accept: { Self.word(in: $0) == word })
        #if DEBUG
            attempt.proofRebuilt = proof.text?.count ?? -1
            attempt.noteProof(proof)
        #endif
        if tracker.coordinates == .heldText {
            return replaceInHeldText(
                deleteCount: deleteCount, text: text, selection: selection, read: units,
                proof: proof, word: word, attempt: attempt, client: client)
        }
        // A proof lacking every edit since an anchor taken after a shortcut compares nothing
        // the app holds against what was typed: the text read places the caret first.
        let provedLate = proof.text.map { $0.count >= deleteCount } ?? false
        let provedFromAnchorOnly =
            tracker.anchoredAfterShortcut && proof.edits == tracker.followed.edits.count
        if !provedLate || provedFromAnchorOnly,
            let resolved = tracker.resolveAfterShortcut(
                units, at: selection,
                word: Array(String(String.UnicodeScalarView(word)).utf16),
                accept: { Self.endsWithWord($0, word) })
        {
            return replaceAfterShortcut(
                resolved, deleteCount: deleteCount, text: text, word: word,
                attempt: attempt, client: client)
        }
        tracker.noteLateProof(of: selection, read: units, proved: provedLate)
        if provedLate {
            return replaceAtFollowed(
                followed, deleteCount: deleteCount, text: text, kind: .late,
                attempt: attempt, client: client)
        }
        if let keyOnWord,
            let unseenEnd = endWordAtUnseenBoundary(
                keyOnWord, selection: selection, read: units,
                attempt: attempt, client: client)
        {
            return unseenEnd
        }
        if let match = tracker.heldTextShown(units, at: selection, cacheForm: false) {
            tracker.useHeldText()
            noteHeld(match, switched: .held)
            attempt.followedCaret = tracker.followed.caret
            attempt.inHeldText = true
            if let caret = tracker.followed.caret, caret >= deleteCount {
                return replaceAtFollowed(
                    caret, deleteCount: deleteCount, text: text,
                    kind: match.lacking == 0 ? .replace : .late, attempt: attempt, client: client)
            }
            return nil
        }
        // The first replacement of a word, a little behind, without the whole word before it
        // (which an app that edited the text before the word would show): taking the answer
        // would replace the letter before the word.
        let behind = followed - selection.location
        if tracker.predictedCaret == nil, behind >= 1,
            behind <= CursorTracker.LatenessBudget.humanPaceEdits,
            Self.word(in: units) != word
        {
            return replaceAtFollowed(
                followed, deleteCount: deleteCount, text: text, kind: .lateGuess,
                attempt: attempt, client: client)
        }
        if isStaleInBurst(selection, read: units, word: word) {
            return replaceAtFollowed(
                followed, deleteCount: deleteCount, text: text, kind: .lateBurst,
                attempt: attempt, client: client)
        }
        return nil
    }

    /// D11 "Sau phím tắt": the text read put the caret anchored after a shortcut elsewhere
    /// (`CursorTracker.resolveAfterShortcut`). The key replaces at the app's caret; where a
    /// late ⌘A typed over the start of the word, the whole word replaces what is left of it.
    private mutating func replaceAfterShortcut(
        _ resolved: CursorTracker.ShortcutResolution, deleteCount: Int,
        text: String, word: [Unicode.Scalar], attempt: Attempt,
        client: some InPlaceClient
    ) -> Outcome? {
        guard let followed = tracker.followed.caret else { return nil }
        let caret = followed + resolved.offset
        var attempt = attempt
        attempt.followedCaret = caret
        guard let kept = resolved.kept else {
            tracker.moveFollowed(by: resolved.offset)
            guard tracker.followed.caret == caret, caret >= deleteCount else { return nil }
            return replaceAtFollowed(
                caret, deleteCount: deleteCount, text: text, kind: .afterShortcut,
                attempt: attempt, client: client)
        }
        guard deleteCount <= word.count, caret >= kept else { return nil }
        tracker.restart(at: caret)
        let whole = String(String.UnicodeScalarView(word.dropLast(deleteCount))) + text
        return replaceAtFollowed(
            caret, deleteCount: kept, text: whole, kind: .restoreStart,
            attempt: attempt, client: client)
    }

    /// The word at the end of `units` is `word`, or ends with it when D20 started `word` right
    /// after other letters ("a" + "erica").
    static func endsWithWord(_ units: [UInt16], _ word: [Unicode.Scalar]) -> Bool {
        let read = Self.word(in: units)
        return read.count >= word.count && read.suffix(word.count).elementsEqual(word)
    }

    /// An answer `prove` could not show late is still stale in a burst
    /// (`LatenessBudget.editsInBurst`) when it is from before every edit kept
    /// (`FollowedText.isBeforeHistory`), unless `read` ends with the whole `word`: the app
    /// then changed the text before the word (autocorrect, smart dashes). While the history
    /// reaches the answer, a failed proof stands, as in a client that ignores the replacement
    /// range (D43).
    private func isStaleInBurst(_ selection: NSRange, read: [UInt16], word: [Unicode.Scalar])
        -> Bool
    {
        tracker.lateness.keyInBurst && selection.length == 0
            && tracker.followed.isBeforeHistory(selection.location) && Self.word(in: read) != word
    }

    /// `replaceIfLate` once the client holds only the word before the caret: the range comes
    /// from the followed caret, and an answer elsewhere is only checked (D11 "Ô chỉ giữ từ
    /// trước con trỏ").
    private mutating func replaceInHeldText(
        deleteCount: Int, text: String, selection: NSRange, read: [UInt16],
        proof: CursorTracker.LateProof, word: [Unicode.Scalar],
        attempt: Attempt, client: some InPlaceClient
    ) -> Outcome? {
        let inWord = tracker.predictedCaret != nil
        if let rebuilt = proof.text, rebuilt.count >= deleteCount,
            let caret = tracker.followed.caret
        {
            keyHeld.answer = proof.form == .cache ? .cache : .before
            keyHeld.lacking = proof.edits
            return replaceAtFollowed(
                caret, deleteCount: deleteCount, text: text, kind: .late,
                attempt: attempt, client: client)
        }
        if tracker.showsDocument(read, at: selection) {
            tracker.useDocumentCoordinates()
            keyHeld.switched = .doc
            return inWord ? mismatch(attempt) : nil
        }
        let answer = selection.location
        // The word being typed, whole, with other units of a word before it than the tracker
        // took (`editor.wordSeparators` set otherwise): the text the client holds now.
        if answer >= deleteCount, read.count == min(answer, Self.readLength),
            read.allSatisfy({ HeldText.isWordUnit($0) }),
            Self.word(in: read) == word
        {
            tracker.anchor(at: answer)
            tracker.learnHeldText(read, at: answer)
            keyHeld.answer = .anchor
            return replaceAtFollowed(
                answer, deleteCount: deleteCount, text: text, kind: .replace,
                attempt: attempt, client: client)
        }
        keyHeld.answer = HeldCheck.Answer.none
        if inWord { return mismatch(attempt) }
        if !tracker.lateness.keyInBurst {
            // A pause: the client may have changed the text, as at a word start in a document.
            tracker.anchor(at: answer)
            tracker.learnHeldText(read, at: answer)
            return nil
        }
        // In a burst (`LatenessBudget.editsInBurst`) the answer is too late to show; the held
        // text is still the one followed.
        guard let caret = tracker.followed.caret, caret >= deleteCount else {
            return mismatch(attempt)
        }
        return replaceAtFollowed(
            caret, deleteCount: deleteCount, text: text, kind: .lateGuess,
            attempt: attempt, client: client)
    }

    func mismatch(_ attempt: Attempt) -> Outcome {
        var result = Outcome(consumed: false, kind: .mismatch)
        result.attempt = attempt
        return result
    }

    mutating func noteHeld(
        _ match: CursorTracker.HeldMatch, switched: HeldCheck.Switch? = nil
    ) {
        keyHeld.answer = match.lacking == 0 ? .now : (match.form == .cache ? .cache : .before)
        keyHeld.lacking = match.lacking
        keyHeld.switched = switched
    }

    /// Replaces at the range `CursorTracker.plan` makes of the app's answer.
    private mutating func replaceAtAnswer(
        _ selection: NSRange, deleteCount: Int, text: String, attempt: Attempt,
        client: some InPlaceClient
    ) -> Outcome {
        var result = Outcome(consumed: true)
        var attempt = attempt
        switch tracker.plan(selection: selection, deleteCount: deleteCount) {
        case .replace(let range):
            attempt.replacement = range
            client.insertText(text, replacementRange: range)
            typedSinceAnswer = []
            tracker.didReplace(range, text: text)
            probeField(after: range, text: text, client: client)
            result.kind = .replace
        case .unsupported:
            result.kind = .unsupported
            result.consumed = false
        case .mismatch:
            result.kind = .mismatch
            result.consumed = false
        }
        result.attempt = attempt
        return result
    }

    /// Replaces the last `deleteCount` units before `followed` with `text`. The range ends at
    /// `followed` even when the end of the word does not change: VS Code (EditContext) and
    /// Firefox move the caret to the end of the replaced range, so a range ending before the
    /// caret would put the next key inside the word.
    mutating func replaceAtFollowed(
        _ followed: Int, deleteCount: Int, text: String,
        kind: PerfLog.Kind, attempt: Attempt,
        client: some InPlaceClient
    ) -> Outcome {
        let range = NSRange(location: followed - deleteCount, length: deleteCount)
        client.insertText(text, replacementRange: range)
        typedSinceAnswer = []
        tracker.didReplace(range, text: text)
        probeField(after: range, text: text, client: client)
        var result = Outcome(consumed: true, kind: kind)
        result.attempt = attempt
        result.attempt?.replacement = range
        return result
    }

    /// While the field is unclassified, asks `selectedRange` once more right after `text`
    /// replaced `range` (`FieldReplacement`). The answer only classifies the field: the
    /// tracker never sees it.
    private mutating func probeField(after range: NSRange, text: String, client: some InPlaceClient)
    {
        guard field.isProbing else { return }
        let answer = ClientRange.sanitized(client.selectedRangeAfterReplacement())
        keyProbe = field.note(
            answer: answer, answerBefore: keyAnswer, replaced: range,
            insertedLength: text.utf16.count)
    }

    /// N3 "Ngoại lệ dò loại ô": while the field is unclassified, a key that only adds `added`
    /// at the caret, after which the word would change if it ended now, replaces the last unit
    /// of `word` with that unit plus `added`, so the probe (`FieldReplacement`) runs before a
    /// Return or Tab restore. Once per activation. nil: the key goes in at the caret, also when
    /// the answer leaves no place to replace.
    mutating func probeFieldEarly(
        adding added: TextBuffer, word: [Unicode.Scalar]?, engine: VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        guard field.isProbing, !probedEarly, let word, let last = word.last, engine.lastShown != nil
        else {
            return nil
        }
        var ending = engine
        guard case .replace = ending.endWord() else { return nil }
        probedEarly = true
        let result = replace(
            deleteCount: 1, insert: TextBuffer([last] + Array(added)), selection: nil,
            client: client, word: word)
        return result.kind == .mismatch || result.kind == .unsupported ? nil : result
    }
}
