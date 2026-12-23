import Foundation
import LynkKeyEngine

/// Starting over from the text of the app when it is not what the engine holds (D11).
extension InPlaceComposer {
    /// D11 "Dựng lại khi lệch": the text changed behind the engine's back. Seeds the engine
    /// with the word really before the caret, reusing the read `replace` made at the same
    /// answer (N3), and applies the key to it. nil: nothing to re-sync with; the engine is
    /// reset.
    mutating func resync(
        _ scalar: Unicode.Scalar, at seen: NSRange, attempt: Attempt?,
        engine: inout VietEngine, client: some InPlaceClient
    ) -> Outcome? {
        let earlier = lateRead?.location == seen.location ? lateRead : nil
        reset(engine: &engine)
        // A read that gave nothing usable is not made again for this key.
        if earlier == nil || earlier?.text != nil,
            var resynced = Self.asResync(
                seedWord(
                    scalar, selection: seen, engine: &engine, client: client,
                    alreadyRead: earlier?.text))
        {
            resynced.attempt = attempt
            return resynced
        }
        engine.reset()
        return nil
    }

    /// `showsKeysTypedSinceAnswer` on the text before `seen`, read once per key (N3): `replace`
    /// may have read it, and `resync` reuses it.
    mutating func answerShowsKeysTypedSinceAnswer(
        _ seen: NSRange, client: some InPlaceClient
    ) -> Bool {
        guard keysTypedSinceAnswer != nil, seen.length == 0, seen.location != NSNotFound,
            seen.location > 0
        else {
            return false
        }
        if lateRead?.location != seen.location {
            lateRead = (seen.location, readBefore(seen.location, client: client))
        }
        return lateRead?.text.map(showsKeysTypedSinceAnswer) ?? false
    }

    /// `read`, the text before an answer of the app, ends with a word that ends with every
    /// unit Lynk Key typed at the caret since the app's previous answer. The app applies edits in
    /// the order sent (D11 "Vì sao"), so an answer that shows the latest of them is not from
    /// an older text, and an edit Lynk Key never saw (⌘A) came before them.
    private func showsKeysTypedSinceAnswer(_ read: String) -> Bool {
        guard let typed = keysTypedSinceAnswer else { return false }
        let word = Self.word(in: Array(read.utf16))
        return word.count >= typed.count && word.suffix(typed.count).elementsEqual(typed)
    }

    /// The engine's word holds letters from before the app's last answer and ends with every
    /// unit typed at the caret since: an edit Lynk Key never saw may have dropped those letters,
    /// which only a read can show in a burst (D11 "Từ đã hết hợp lệ").
    func wordGoesOnPastKeysTypedSinceAnswer(_ engine: VietEngine) -> Bool {
        guard let typed = keysTypedSinceAnswer else { return false }
        let word = engine.shown
        return word.count > typed.count && word.suffix(typed.count).elementsEqual(typed)
    }

    /// `keyTypedSinceAnswer` as precomposed scalars; nil under two units, since Chromium's cache
    /// answers an older text followed by the unit inserted at the caret last (`CursorTracker.prove`,
    /// form (b)).
    private var keysTypedSinceAnswer: [Unicode.Scalar]? {
        let typed = String(decoding: keyTypedSinceAnswer, as: UTF16.self)
            .precomposedStringWithCanonicalMapping
        return keyTypedSinceAnswer.count >= 2 ? Array(typed.unicodeScalars) : nil
    }

    /// A seeded outcome relabelled as a D11 re-sync; nil when nothing was seeded.
    private static func asResync(_ seeded: Outcome?) -> Outcome? {
        guard var outcome = seeded, outcome.kind == .seed || outcome.kind == .seedPass else {
            return nil
        }
        outcome.kind = outcome.kind == .seed ? .resync : .resyncPass
        return outcome
    }

    // MARK: - D4 "Ranh giới từ không tới bộ gõ"

    /// The key put `typed` at the caret without a range and its word goes on: an unseen word
    /// end may follow it (`UnseenWordEnd`).
    mutating func noteKeyAtCaret(
        _ scalar: Unicode.Scalar, typed: String, engineAtKey: VietEngine,
        engine: VietEngine
    ) {
        guard engine.isComposing else { return }
        var keys = keyKeysAtCaret
        keyKeysAtCaret = []  // not read past this point of the key; keeps the buffer unique
        if keys.count >= UnseenWordEnd.keyLimit {
            keys.removeFirst(keys.count - UnseenWordEnd.keyLimit + 1)
        }
        keys.append(
            UnseenWordEnd.KeyAtCaret(
                engineBefore: engineAtKey, key: scalar, typed: Array(typed.utf16)))
        keysAtCaret = keys
    }

    /// The text read before `selection` shows an unseen word end in the word `keyOnWord` holds
    /// (`UnseenWordEnd.find`): the caret is anchored at the app's answer and the split is sent
    /// in one `insertText`. nil: no such word end.
    mutating func endWordAtUnseenBoundary(
        _ keyOnWord: (engine: VietEngine, key: Unicode.Scalar),
        selection: NSRange, read: [UInt16], attempt: Attempt,
        client: some InPlaceClient
    ) -> Outcome? {
        guard tracker.coordinates == .document, selection.length == 0,
            let followed = tracker.followed.caret,
            let unseenEnd = UnseenWordEnd.find(
                read: read, caret: selection.location, followed: followed,
                word: keyOnWord.engine, key: keyOnWord.key,
                keysAtCaret: keyKeysAtCaret, typedSinceAnswer: keyTypedSinceAnswer),
            ClientRange.isUsable(position: selection.location)
        else { return nil }
        tracker.anchor(at: selection.location)
        keyWordAfterUnseenEnd = unseenEnd
        var attempt = attempt
        attempt.followedCaret = selection.location
        return replaceAtFollowed(
            selection.location, deleteCount: unseenEnd.range.length, text: unseenEnd.text,
            kind: .unseenWordEnd, attempt: attempt, client: client)
    }

    /// The engine goes on with the word after an unseen word end, the key applied; the word
    /// state that belonged to the word before it is dropped.
    mutating func beginWordAfterUnseenEnd(
        _ unseenEnd: UnseenWordEnd, key: Unicode.Scalar, result: Outcome,
        engine: inout VietEngine
    ) {
        engine = unseenEnd.engine
        checkedLockedWord = false
        passThroughWord = nil
        restoredDouble = nil
        restoredWord = nil
        produced = nil
        if !engine.isComposing {
            let wordBefore = unseenEnd.engineBeforeKey.shown
            noteWordEnded(
                by: key, action: unseenEnd.action, result: result, word: wordBefore,
                tracked: !wordBefore.isEmpty, engineBefore: unseenEnd.engineBeforeKey)
        }
    }

    // MARK: - D11 "Từ đã hết hợp lệ"

    /// The engine follows no word past 7 letters (D33), so nothing in it shows a Return the app kept
    /// to itself, and the next words would go on as part of that one. The caret, when whitespace
    /// stands before it; once after each pause (`unseenKeyPause`).
    mutating func unseenEndOfLongWord(client: some InPlaceClient) -> NSRange? {
        pausedInWord = false
        let selection = askSelection(client: client)
        guard selection.length == 0, selection.location != NSNotFound, selection.location > 0,
            let last = readBefore(selection.location, client: client)?.utf16.last,
            UnseenWordEnd.isWordEndSpace(last)
        else { return nil }
        return selection
    }

    /// On the first mark key of a word past valid (D30), reads the word before the caret once:
    /// if it is not the engine's word, starts over from the real text and applies the key.
    /// Such a word's keys ask nothing, so a text the app replaced without telling the input
    /// method (⌘A in Chrome's address bar) would otherwise go unnoticed. nil: handle the key
    /// as usual.
    mutating func checkLockedWord(
        _ scalar: Unicode.Scalar, settled: Bool, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        checkedLockedWord = true
        let selection = askSelection(client: client)
        lockedCheckSelection = selection
        // A selection here is the app's (an autocomplete, text selected with a shortcut the
        // input method never saw): the word before it counts, the key replaces it either way.
        guard selection.location != NSNotFound, selection.length != NSNotFound,
            selection.location >= 0, selection.length >= 0
        else { return nil }
        let read: String?
        if selection.location == 0 {
            read = nil
        } else {
            let text = readBefore(selection.location, client: client)
            lateRead = (selection.location, text)
            guard let text else { return nil }
            read = text
        }
        if Self.endsWithWord(read.map { Array($0.utf16) } ?? [], engine.shown) {
            if tracker.followed.caret == nil, selection.length == 0 {
                tracker.anchor(at: selection.location)
                tracker.learnHeldText(read.map { Array($0.utf16) } ?? [], at: selection.location)
            }
            return nil
        }
        // The app may answer from before the last keys of this word.
        let shown = engine.shown
        if let read,
            tracker.rebuild(
                Array(read.utf16), at: selection, accept: { Self.word(in: $0) == shown }) != nil
        {
            return nil
        }
        if let read,
            let outcome = endWordAtUnseenBoundary(
                (engine, scalar), selection: selection, read: Array(read.utf16),
                attempt: Attempt(
                    deleteCount: 0, selection: selection, predictedCaret: tracker.predictedCaret,
                    followedCaret: tracker.followed.caret, insertedLength: 0),
                client: client), let unseenEnd = keyWordAfterUnseenEnd
        {
            beginWordAfterUnseenEnd(unseenEnd, key: scalar, result: outcome, engine: &engine)
            return outcome
        }
        // In a burst the app may answer from an older text (D11 "Dựng lại khi lệch").
        guard settled || read.map(showsKeysTypedSinceAnswer) == true else { return nil }
        reset(engine: &engine)
        if let resynced = Self.asResync(
            seedWord(
                scalar, selection: selection, engine: &engine, client: client,
                alreadyRead: read, allowSelection: true))
        {
            return resynced
        }
        // Nothing to seed (no word, or one the engine cannot track): the key starts a word.
        engine.reset()
        var outcome = character(scalar, selection: selection, engine: &engine, client: client)
        if outcome.kind == .pass { outcome.kind = .resyncPass }
        return outcome
    }
}
