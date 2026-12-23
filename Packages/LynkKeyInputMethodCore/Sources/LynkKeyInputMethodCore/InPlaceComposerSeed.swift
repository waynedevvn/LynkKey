import Foundation
import LynkKeyEngine

/// Seeding the engine with the word read before the caret (D20, and the D11 re-sync).
extension InPlaceComposer {
    // MARK: - D20 "Thêm dấu cho từ đã gõ"

    /// The answer a D20 read starts from, after the late-answer proof (`answerForRead`).
    private struct ReadAnswer {
        var selection: NSRange
        /// The text before `selection`, when read.
        var read: String?
        var didRead = false
        /// Behind the followed caret, not proved late, and in a burst: neither anchored at
        /// nor seeded from.
        var staleInBurst = false
        #if DEBUG
            var check = TypedWordReadProof()
        #endif

        /// A read that gave nothing usable is not made again for this key (N3).
        var allowsSeed: Bool { !(didRead && read == nil || staleInBurst) }
    }

    /// D20: seeds the engine with the word right before the caret, as displayed, and applies
    /// the key to it in place or at the caret. Any odd answer from the client means no seed
    /// (D18).
    ///
    /// `letter`: a plain letter, not a mark key. Whether it joins the word is decided before
    /// anything is sent (`seedWord`), so a letter that does not join makes the same calls as
    /// an unseeded key after the read.
    mutating func addMarks(
        _ scalar: Unicode.Scalar, letter: Bool = false, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        #if DEBUG
            prepareShadow(for: scalar, engine: engine)
            let afterBackspace = armedBackspaceWait != nil
        #endif
        let answer = answerForRead(askSelection(client: client), client: client)
        let afterShortcut = shortcutSinceAnswer
        shortcutSinceAnswer = false
        let selection = answer.selection
        if !answer.staleInBurst, selection.length == 0, selection.location != NSNotFound,
            selection.location >= 0
        {
            tracker.anchor(at: selection.location, afterShortcut: afterShortcut)
            if let read = answer.read {
                tracker.learnHeldText(Array(read.utf16), at: selection.location)
            }
        }
        var outcome =
            answer.allowsSeed
            ? seedWord(
                scalar, selection: selection, engine: &engine, client: client,
                alreadyRead: answer.read,
                rule: letter ? .letter : .mark)
            : nil
        if var failed = outcome, failed.kind == .mismatch || failed.kind == .unsupported {
            // Nothing was sent and the engine and caret were reset: the key goes in as typed.
            failed.consumed = typeCharacter(scalar, client: client)
            outcome = failed
        }
        if outcome == nil {
            // With an empty engine the key never replaces text, so it asks nothing more.
            engine.reset()
            outcome = character(scalar, selection: selection, engine: &engine, client: client)
            if outcome?.kind == .pass || outcome?.kind == .insert { outcome?.kind = .seedNone }
        }
        var traced = outcome ?? Outcome()
        #if DEBUG
            let seeded =
                traced.kind == .seed || traced.kind == .seedPass || traced.kind == .seedKept
            var check = answer.check
            check.afterBackspace = afterBackspace
            check.staleInBurst = answer.staleInBurst
            traced.typedWordRead = TypedWordRead(trigger: letter ? .letter : .mark, seeded: seeded)
            traced.typedWordReadProof = check
        #endif
        return traced
    }

    /// The answer a D20 read starts from. The app may answer from before the last ⌫: when the
    /// D20 read at its answer plus the edits it lacks ends at the followed caret, the read is
    /// that text there (D11 "App trả lời chậm"; `CursorTracker.prove`, `cacheForm`).
    private mutating func answerForRead(_ selection: NSRange, client: some InPlaceClient)
        -> ReadAnswer
    {
        var answer = ReadAnswer(selection: selection)
        #if DEBUG
            answer.check = TypedWordReadProof(
                selection: selection, followedCaret: tracker.followed.caret,
                editsSinceOnTimeAnswer: tracker.lateness.editsSinceOnTimeAnswer,
                editsInBurst: tracker.lateness.editsInBurst, keyInBurst: tracker.lateness.keyInBurst
            )
        #endif
        guard let caret = tracker.followed.caret, selection.length == 0,
            selection.location != NSNotFound,
            selection.location >= 0, !tracker.followed.edits.isEmpty
        else {
            return answer
        }
        answer.didRead = true
        answer.read = readBefore(selection.location, client: client)
        let proof = answer.read.map {
            tracker.prove(
                Array($0.utf16), at: selection, cacheForm: true, requireDeletedText: true,
                accept: { _ in true })
        }
        #if DEBUG
            answer.check.proof = proof
            if let read = answer.read.map({ Array($0.utf16) }) {
                let typed = tracker.followed.typedBeforeCaret
                answer.check.readUnits = read.count
                answer.check.unitsAsTyped =
                    zip(read.reversed(), typed.reversed()).prefix { $0 == $1 }.count
            }
        #endif
        let units = answer.read.map { Array($0.utf16) }
        if let rebuilt = proof?.text {
            let count = min(caret, Self.readLength, rebuilt.count)
            answer.read = String(decoding: rebuilt.suffix(count), as: UTF16.self)
            answer.selection = NSRange(location: caret, length: 0)
            readProvedLate = true
            if tracker.coordinates == .heldText {
                keyHeld.answer = proof?.form == .cache ? .cache : .before
                keyHeld.lacking = proof?.edits
            }
        } else if tracker.coordinates == .document, let units,
            let match = tracker.heldTextShown(units, at: selection, cacheForm: true)
        {
            // The client holds only the word before the caret: the word is the held text after
            // every edit, where the client takes the range once it has applied them.
            tracker.useHeldText()
            noteHeld(match, switched: .held)
            if let now = tracker.followed.caret, let held = tracker.followed.held {
                answer.read = String(
                    decoding: held.known.suffix(min(now, Self.readLength)), as: UTF16.self)
                answer.selection = NSRange(location: now, length: 0)
                readProvedLate = match.lacking > 0
            }
        } else if tracker.coordinates == .heldText {
            if selection.location == caret {
                keyHeld.answer = .now
            } else if let units, tracker.showsDocument(units, at: selection) {
                // Followed again from the answer, in the coordinates of the document.
                tracker.useDocumentCoordinates()
                keyHeld.switched = .doc
            } else {
                keyHeld.answer = HeldCheck.Answer.none
                // As in `replaceInHeldText`; after a pause `addMarks` anchors at the answer.
                if tracker.lateness.keyInBurst { answer.staleInBurst = true }
            }
        } else if selection.location < caret, tracker.lateness.keyInBurst {
            // Not proved, but in a burst (`LatenessBudget.editsInBurst`): the app is further
            // behind than `rebuild` replays. Anchoring here would move the followed caret back,
            // and the next word's first replacement would land in this word.
            answer.staleInBurst = true
        }
        return answer
    }

    #if DEBUG
        /// The key alone on an empty engine: what the document would get without a seed.
        private mutating func prepareShadow(for scalar: Unicode.Scalar, engine: VietEngine) {
            var plain = engine
            plain.reset()
            _ = plain.handle(scalar)
            pendingShadow = plain
            lastSeededWord = []
        }
    #endif

    /// How `seedWord` decides whether the key joins the word read.
    enum SeedRule {
        /// D11 re-sync: the key always applies to the word read.
        case resync
        /// D20, a tone or transform key typed first after a reset.
        case mark
        /// D20, a plain letter typed first after a reset ("Chữ cái gõ sát chữ có sẵn").
        case letter
    }

    /// Seeds the engine with the word before `selection` and applies the key; nil when
    /// nothing was seeded and the caller handles the key as the first of a new word.
    /// `alreadyRead`: the text of the same range, when the caller read it (one read per key,
    /// N3). `allowSelection`: a selection after the word is an app's suggestion (D11); D20
    /// itself never seeds with a selection.
    mutating func seedWord(
        _ scalar: Unicode.Scalar, selection: NSRange, engine: inout VietEngine,
        client: some InPlaceClient, alreadyRead: String? = nil,
        allowSelection: Bool = false, rule: SeedRule = .resync
    ) -> Outcome? {
        if selection.location == NSNotFound || selection.length == NSNotFound {
            readFailed()  // no position: no read, the key starts a word
            return nil
        }
        guard selection.location >= 0, selection.length == 0 || allowSelection else { return nil }
        let location = selection.location
        if location == 0 {
            before = .noWord
            return nil
        }
        guard let text = textForSeed(before: location, alreadyRead: alreadyRead, client: client)
        else { return nil }
        tracker.learnHeldText(Array(text.utf16), at: location)
        let word = Self.trailingWord(text)
        if word.isEmpty {
            before = .noWord
            return nil
        }
        let addsMarksToTypedWord = rule != .resync
        // The word may go on before what was read: too long to be one the engine tracks.
        if word.count == text.unicodeScalars.count && location > text.utf16.count {
            return addsMarksToTypedWord
                ? continueForeignWord(
                    word, scalar, location: location, whole: false,
                    engine: &engine, client: client) : nil
        }
        if rule != .resync, let remembered = keyRestoredDouble, remembered.shown == word,
            let outcome = applyToRestoredDouble(
                remembered, scalar, selection: selection, engine: &engine,
                client: client)
        {
            return outcome
        }
        // Exception (a) wins: an upper-case key after a lower-case letter starts a new word.
        if rule != .resync, let restored = keyRestoredWord, restored.shown == word,
            !Self.startsNewWord(scalar, after: word),
            let outcome = retypeRestoredWord(
                word, scalar, selection: selection, engine: &engine, client: client)
        {
            return outcome
        }
        // Every scalar the engine accepts is in the BMP, so scalar counts are UTF-16 counts.
        guard word.allSatisfy({ $0.utf16.count == 1 }), engine.seed(displayed: word) else {
            return addsMarksToTypedWord
                ? continueForeignWord(
                    word, scalar, location: location, engine: &engine, client: client) : nil
        }
        keySeededWord = word
        // D20 "Từ hệ thống vừa sửa": keep the text; the engine goes on from the word shown.
        if rule == .mark, let own = keyProduced,
            Self.isSystemFix(word, of: own, key: scalar, options: engine.options)
        {
            noteSeeded(word, engine: engine)
            return Outcome(consumed: true, kind: .seedKept)
        }
        let lockedBefore = engine.isSpellingLocked
        let action = engine.handle(scalar)
        guard
            Self.keyJoins(
                scalar, word: word, action: action, rule: rule, lockedBefore: lockedBefore,
                validPrefix: Self.isValidPrefix(engine))
        else {
            engine.reset()
            return nil
        }
        noteSeeded(word, engine: engine)
        return applySeededKey(
            scalar, action: action, word: word, selection: selection, engine: &engine,
            client: client)
    }

    /// The text `seedWord` reads before `location`: `alreadyRead` when the caller has it,
    /// else one read. nil: nothing usable.
    private mutating func textForSeed(
        before location: Int, alreadyRead: String?,
        client: some InPlaceClient
    ) -> String? {
        if let alreadyRead {
            // Shorter than `readLength` when rebuilt from a late answer (`answerForRead`).
            return alreadyRead.utf16.count <= location ? alreadyRead : nil
        }
        guard !readUnavailable else { return nil }
        return readBefore(location, client: client)
    }

    /// Sends what the engine made of the key on the seeded `word` before `selection`.
    mutating func applySeededKey(
        _ scalar: Unicode.Scalar, action: Action, word: [Unicode.Scalar],
        selection: NSRange, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        switch action {
        case .passThrough:
            // D20 does not apply ("viet" + j → "vietj"); the engine keeps the word, so the
            // next keys continue it (the seed is the D4 baseline).
            return typeIntoSeededWord(scalar, location: selection.location, client: client)
        case .replace(let deleteCount, let insert):
            guard deleteCount <= word.count else {
                reset(engine: &engine)
                return Outcome(consumed: false, kind: .mismatch)
            }
            var result = replace(
                deleteCount: deleteCount, insert: insert, selection: selection, client: client)
            // `.insert`: the key only added to the word read, already written at the caret.
            if result.kind == .replace || result.kind == .insert {
                result.kind = .seed
            } else {
                reset(engine: &engine)
                result.consumed = false
            }
            if !engine.isComposing { tracker.invalidate() }
            return result
        }
    }

    /// Whether the key, applied with `action` to the seeded `word`, belongs to it: D20 and
    /// its exceptions (a) and (c), D20 "Chữ cái gõ sát chữ có sẵn" for a letter. A word
    /// locked by spelling before the key is not Vietnamese and takes every key (exception
    /// (b), which wins over (a)); a re-sync always joins. `validPrefix`: the word after the
    /// key (`isValidPrefix`).
    static func keyJoins(
        _ key: Unicode.Scalar, word: [Unicode.Scalar], action: Action, rule: SeedRule,
        lockedBefore: Bool, validPrefix: Bool
    ) -> Bool {
        guard rule != .resync, !lockedBefore else { return true }
        if startsNewWord(key, after: word) {
            // A mark key that changed the word added no letter.
            guard rule == .mark, case .replace(let deleteCount, _) = action, deleteCount > 0 else {
                return false
            }
        }
        if validPrefix { return true }
        switch rule {
        case .resync:
            return true
        case .letter:
            return false
        case .mark:
            // (c): a mark key that was not applied starts a new word; a double key (D26) was.
            if case .passThrough = action { return false }
            return true
        }
    }

    /// The engine's word is the app's text: a word locked by spelling needs no D11 check
    /// against it (`checkLockedWord`).
    mutating func noteSeeded(_ word: [Unicode.Scalar], engine: VietEngine) {
        if engine.isSpellingLocked { checkedLockedWord = true }
        #if DEBUG
            lastSeededWord = word
        #endif
    }

    /// The key goes into the seeded word unchanged, typed at the caret (N3).
    private mutating func typeIntoSeededWord(
        _ scalar: Unicode.Scalar, location: Int,
        client: some InPlaceClient
    ) -> Outcome {
        let consumed = typeCharacter(scalar, client: client)
        tracker.didReplace(
            NSRange(location: location, length: 0), text: String(Character(scalar)), atCaret: true)
        return Outcome(consumed: consumed, kind: .seedPass)
    }

    /// D20 exception (a): an upper-case key after a word that ends with a lower-case letter.
    static func startsNewWord(_ key: Unicode.Scalar, after word: [Unicode.Scalar]) -> Bool {
        guard Character(key).isUppercase else { return false }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: word)
        // The last character, not scalar: decomposed text ends with a mark.
        return String(view).last?.isLowercase == true
    }

    /// D20 exception (b) for a word `seed` cannot take: if it is all letters, the key and the
    /// rest of the word go in unchanged (D33's state, `VietEngine.seedOverflow`) until the
    /// word ends. nil: not letters ("abc123"), the key starts a new word.
    /// `whole`: the read holds the whole word.
    mutating func continueForeignWord(
        _ word: [Unicode.Scalar], _ scalar: Unicode.Scalar, location: Int,
        whole: Bool = true, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        guard word.allSatisfy({ CharacterSet.letters.contains($0) }) else {
            engine.reset()
            return nil
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: word)
        // Characters, as the app's Delete removes them. Fewer than the real word when the
        // read is cut: the state then ends early and the next key reads again.
        engine.seedOverflow(shown: String(view).count)
        guard case .passThrough = engine.handle(scalar) else {
            engine.reset()
            return nil
        }
        passThroughWord = whole ? word + [scalar] : nil
        #if DEBUG
            lastSeededWord = word
        #endif
        return typeIntoSeededWord(scalar, location: location, client: client)
    }

    /// The letters (with combining marks, digits) at the end of `text`.
    static func trailingWord(_ text: String) -> [Unicode.Scalar] {
        var word: [Unicode.Scalar] = []
        for scalar in text.unicodeScalars.reversed() {
            guard CharacterSet.alphanumerics.contains(scalar) else { break }
            word.append(scalar)
        }
        word.reverse()
        return word
    }
}
