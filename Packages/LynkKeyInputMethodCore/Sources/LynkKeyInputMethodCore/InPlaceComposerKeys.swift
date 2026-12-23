import Foundation
import LynkKeyEngine

/// The path of one key: what each kind of key does to the word being typed.
extension InPlaceComposer {
    // MARK: - Keys

    /// ⌘ went up with no key reaching the input method (`UnseenShortcut`): the app may have
    /// run a menu key equivalent (⌘A in TextEdit). One `selectedRange` (D11 "Sau phím tắt")
    /// tells. A caret with no selection keeps the word (⌘ pressed alone, a system shortcut)
    /// when it is the caret this composer follows, or when it follows none; any other answer
    /// is handled as a shortcut key.
    public mutating func unseenShortcut(
        time: TimeInterval?, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        if commitPending { reset(engine: &engine) }
        let answer = Self.selectedRange(of: client)
        let followed = tracker.predictedCaret ?? tracker.followed.caret
        if answer.location != NSNotFound, answer.length == 0,
            followed == nil || followed == answer.location
        {
            return Outcome(kind: .shortcutKept)
        }
        return handle(.ignore, time: time, engine: &engine, client: client)
    }

    /// Types the characters held after a ⌘ shortcut the app had not run yet (`ModifierCopies`) in
    /// one insertion at the caret, which the app places after the shortcut's command (D11 "Bản sao
    /// phím bổ trợ"). They start a new word without the D20 read, as the app still answers with its
    /// state before the shortcut. The caret stays unfollowed, as after the shortcut.
    public mutating func typeHeld(
        _ keys: [Unicode.Scalar], engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        if commitPending { reset(engine: &engine) }
        var text: [Unicode.Scalar] = []
        for key in keys {
            switch engine.handle(key) {
            case .passThrough:
                text.append(key)
            case .replace(let deleteCount, let insert):
                text.removeLast(min(deleteCount, text.count))
                text += Array(insert)
            }
        }
        guard !text.isEmpty else { return Outcome(kind: .heldTyped) }
        let typed = String(String.UnicodeScalarView(text))
        typedSinceAnswer += typed.utf16
        client.insertText(
            typed, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        return Outcome(consumed: true, kind: .heldTyped)
    }

    /// One key in in-place mode. `time` is the event's timestamp (nil if unknown).
    public mutating func handle(
        _ route: KeyRoute, time: TimeInterval?, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        if commitPending { reset(engine: &engine) }
        #if DEBUG
            // Feed the key to the unseeded shadow before the real engine changes.
            if shadow != nil {
                if case .character(let c) = route, engine.isComposing {
                    _ = shadow?.handle(c)
                } else {
                    shadow = nil
                }
            }
            var outcome = handleTracked(route, time: time, engine: &engine, client: client)
            if outcome.typedWordRead?.seeded == true, let plain = pendingShadow {
                shadow = plain
                shadowPrefix = lastSeededWord
            }
            pendingShadow = nil
            if let shadow, engine.isComposing, engine.lastShown != nil {
                outcome.seedDiffers = engine.shown != shadowPrefix + shadow.shown
            } else {
                self.shadow = nil
            }
            outcome.backspaceWait = keyWait
            outcome.held = heldAfterKey
            outcome.answeredMidReplacement = answeredMidReplacement
            outcome.fieldProbe = keyProbe
            outcome.fieldClassification = field.classification
            return outcome
        #else
            var outcome = handleTracked(route, time: time, engine: &engine, client: client)
            outcome.backspaceWait = keyWait
            outcome.held = heldAfterKey
            outcome.answeredMidReplacement = answeredMidReplacement
            outcome.fieldProbe = keyProbe
            outcome.fieldClassification = field.classification
            return outcome
        #endif
    }

    private var heldAfterKey: HeldCheck {
        var check = keyHeld
        check.inHeldText = tracker.coordinates == .heldText
        check.length = check.inHeldText ? tracker.followed.caret : nil
        return check
    }

    /// `handleKey`, then whether the key undid a mark by a double key (`undidMarkLetters`).
    private mutating func handleTracked(
        _ route: KeyRoute, time: TimeInterval?, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        keySeededWord = nil
        var shownBefore: [Unicode.Scalar]?
        if case .character = route, engine.lastShown != nil { shownBefore = engine.shown }
        if case .character = route, !engine.isComposing { undidMarkLetters = nil }  // a new word
        let outcome = handleKey(route, time: time, engine: &engine, client: client)
        if case .character(let key) = route, engine.lastShown != nil,
            let prior = shownBefore ?? keySeededWord,
            Self.undidMark(before: prior, after: engine.shown, key: key)
        {
            undidMarkLetters = engine.shown.count
        }
        if case .backspace = route, let letters = undidMarkLetters, engine.shown.count < letters {
            undidMarkLetters = nil
        }
        return outcome
    }

    private mutating func handleKey(
        _ route: KeyRoute, time: TimeInterval?, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        let settled = isSettled(at: time)
        let sinceLast: TimeInterval? = time.flatMap { t in lastEventTime.map { t - $0 } }
        if let time { lastEventTime = time }
        lateRead = nil
        readProvedLate = false
        keyHeld = HeldCheck()
        answeredMidReplacement = false
        keyAnswer = nil
        keyProbe = nil
        keyTypedSinceAnswer = typedSinceAnswer
        keyKeysAtCaret = keysAtCaret
        keysAtCaret = []
        keyWordAfterUnseenEnd = nil
        lockedCheckSelection = nil
        tracker.lateness.keyInBurst = !settled
        armBackspaceWait(sinceLast: sinceLast)
        if let sinceLast, sinceLast >= Self.unseenKeyPause {
            checkedLockedWord = false
            pausedInWord = engine.isComposing
        }
        let lastProduced = takeProducedWord(for: route)
        let lastRestoredDouble = restoredDouble
        restoredDouble = nil
        keyRestoredDouble = nil
        if case .character = route, let lastRestoredDouble, lastRestoredDouble.released {
            keyRestoredDouble = lastRestoredDouble
        }
        let lastRestoredWord = restoredWord
        restoredWord = nil
        keyRestoredWord = nil
        if case .character(let scalar) = route, let lastRestoredWord,
            lastRestoredWord.isRetyped(by: scalar)
        {
            keyRestoredWord = lastRestoredWord
        }
        let lastRetype = firstRetypedKey
        firstRetypedKey = nil
        keyFirstRetypedKey = nil
        if case .character(let scalar) = route, let lastRetype,
            lastRetype.typed == 0 || lastRetype.isRetyped(by: scalar)
        {
            keyFirstRetypedKey = lastRetype
        }

        switch route {
        case .ignore:
            // D4: shortcuts, Esc only reset; nothing is restored.
            reset(engine: &engine)
            shortcutSinceAnswer = true
            return Outcome(kind: .reset)
        case .move, .step:
            // D4, as `ignore`. The app may apply the key, and those before it in the run,
            // after this composer's next call.
            let caret = tracker.followed.caret
            reset(engine: &engine)
            moveNotApplied = KeyNotApplied.run(keyMoveRun, then: route, caret: caret)
            return Outcome(kind: .reset)
        case .backspace:
            if !engine.isComposing, var remembered = lastRestoredDouble {
                remembered.backspace()
                if !remembered.shown.isEmpty, remembered.composition.isComposing {
                    restoredDouble = remembered
                }
            }
            if !engine.isComposing, var restored = lastRestoredWord {
                restored.backspace()
                if !restored.shown.isEmpty { restoredWord = restored }
            }
            let composedBefore = engine.isComposing ? engine.shown : nil
            if engine.isComposing, engine.lastShown == nil, var word = passThroughWord,
                !word.isEmpty
            {
                word.removeLast()
                passThroughWord = word
            } else {
                passThroughWord = nil
            }
            let outcome = handleBackspace(lastProduced: lastProduced, engine: &engine)
            // ⌫ right after the first retyped key: the typist took it back.
            // D32 deletes a word of one character whole; the key went on it all the same.
            if var retype = lastRetype, retype.typed == 1, composedBefore == retype.composed,
                engine.isComposing || retype.composed.count == 1
            {
                let shown = engine.isComposing ? engine.shown : []
                retype.typed = 0
                retype.composed = shown
                firstRetypedKey = retype
            }
            return outcome
        case .endWord:
            if let retype = lastRetype, retype.typed == 0, showsRetyped(retype, engine: engine) {
                return endTakenBack(retype, engine: &engine, client: client)
            }
            return handleEndWord(engine: &engine, client: client)
        case .character(let scalar):
            return handleCharacter(scalar, settled: settled, engine: &engine, client: client)
        }
    }

    /// Hands the produced word to this key, its last one; a character right after the one ⌫
    /// over the word-ending character may compare with it (`keyProduced`). Returns the word
    /// as it was before this key.
    private mutating func takeProducedWord(for route: KeyRoute) -> ProducedWord? {
        let lastProduced = produced
        produced = nil
        keyProduced = nil
        if case .character = route, let lastProduced, lastProduced.backspaced {
            keyProduced = lastProduced.word
        }
        return lastProduced
    }

    /// ⌫ is never consumed and makes no client call (D32, N3): the app's own Delete removes
    /// the last character shown, marks included, and the engine drops the same letter.
    private mutating func handleBackspace(lastProduced: ProducedWord?, engine: inout VietEngine)
        -> Outcome
    {
        let wasComposing = engine.isComposing
        let recordedBefore = tracker.followed.editsRecorded
        typedSinceAnswer = []
        engine.backspace()
        if wasComposing {
            tracker.backspacePassedThrough()
        } else {
            tracker.backspaceOutsideWord()
        }
        if !engine.isComposing {
            tracker.endWord()
            before = .unknown
            checkedLockedWord = false
        }
        if !wasComposing, let lastProduced, !lastProduced.backspaced {
            // The one ⌫ over the character that ended the produced word.
            produced = ProducedWord(word: lastProduced.word, backspaced: true)
        }
        if tracker.followed.editsRecorded != recordedBefore,
            let pending = tracker.caretBeforeDeletion
        {
            caretBeforeLastDeletion = pending
        }
        return Outcome()
    }

    /// Return, Tab, keypad Enter: restore the word if needed (D4), then let the app handle
    /// the key, whose effect is unknown (Tab may focus another field). A field that selects
    /// then types would run the key on the selection and drop the restored word, so there
    /// the word stays as shown (`FieldReplacement`).
    private mutating func handleEndWord(engine: inout VietEngine, client: some InPlaceClient)
        -> Outcome
    {
        var result = Outcome()
        let wordBefore = engine.isComposing ? engine.shown : nil
        let ending = engine
        var remembered: RestoredDouble?
        var restored: RestoredWord?
        if engine.isComposing, engine.lastShown == nil, engine.options.autoRestore,
            let passThroughWord,
            !passThroughWord.isEmpty
        {
            restored = RestoredWord(shown: passThroughWord)
        }
        let end = engine.endWord()
        if case .passThrough = end, ending.lastShown != nil, let wordBefore {
            restored = Self.restoredWord(ending, word: wordBefore, deleteCount: 0, insert: [])
        }
        if case .replace(let deleteCount, let insert) = end {
            if field.classification == .selectsThenTypes {
                result.restoreSkipped = true
            } else {
                result = replace(
                    deleteCount: deleteCount, insert: insert, selection: nil, client: client,
                    word: wordBefore)
                if result.kind != .mismatch, result.kind != .unsupported, let wordBefore {
                    remembered = Self.restoredDouble(
                        ending, word: wordBefore, deleteCount: deleteCount,
                        insert: Array(insert))
                    restored = Self.restoredWord(
                        ending, word: wordBefore, deleteCount: deleteCount,
                        insert: Array(insert))
                }
            }
        }
        reset(engine: &engine)
        restoredDouble = remembered
        restoredWord = restored
        result.consumed = false
        return result
    }

    private mutating func handleCharacter(
        _ scalar: Unicode.Scalar, settled: Bool, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        if let retype = keyFirstRetypedKey, showsRetyped(retype, engine: engine) {
            if retype.typed == 0, let double = retype.double,
                let outcome = reapplyToRestoredDouble(
                    retype, double, scalar, engine: &engine, client: client)
            {
                return outcome
            }
            if retype.isRetyped(by: scalar),
                retype.typed > 0 || !Self.startsNewWord(scalar, after: retype.word),
                let outcome = retypeDeletedLetters(retype, scalar, engine: &engine, client: client)
            {
                return outcome
            }
            if retype.typed == 0 {
                return firstKeyAgain(retype, scalar, engine: &engine, client: client)
            }
        }
        if pausedInWord, engine.isComposing, engine.lastShown == nil, !readUnavailable,
            let selection = unseenEndOfLongWord(client: client)
        {
            reset(engine: &engine)
            tracker.anchor(at: selection.location)
            return character(
                scalar, selection: selection, settled: settled, engine: &engine, client: client)
        }
        // D20 reads at any pace, keys in a burst included (D20, "Phạm vi").
        if !engine.isComposing, addMarksEnabled, before == .unknown, !readUnavailable {
            if Self.isMarkKey(scalar, method: engine.options.inputMethod) {
                return addMarks(scalar, letter: false, engine: &engine, client: client)
            }
            if Self.isLetter(scalar) {
                return addMarks(scalar, letter: true, engine: &engine, client: client)
            }
        }
        if engine.isSpellingLocked, !checkedLockedWord, !readUnavailable,
            settled || wordGoesOnPastKeysTypedSinceAnswer(engine),
            Self.isMarkKey(scalar, method: engine.options.inputMethod),
            let outcome = checkLockedWord(scalar, settled: settled, engine: &engine, client: client)
        {
            return outcome
        }
        return character(scalar, selection: nil, settled: settled, engine: &engine, client: client)
    }

    private func isSettled(at time: TimeInterval?) -> Bool {
        guard let time, let last = lastEventTime else { return true }
        return time - last >= Self.settleInterval || time < last
    }

    /// Tone and transform keys of the typing method (D20 applies to both): Telex and
    /// Telex đơn giản s f r x j z a e o w d (any case, D34), VNI digits.
    static func isMarkKey(_ scalar: Unicode.Scalar, method: EngineOptions.InputMethod) -> Bool {
        let v = scalar.value
        switch method {
        case .vni:
            return v >= 0x30 && v <= 0x39
        case .telex, .simpleTelex:
            guard v < 0x80 else { return false }
            let lower = (v >= 0x41 && v <= 0x5A) ? v + 0x20 : v
            return "sfrxjzaeowd".unicodeScalars.contains { $0.value == lower }
        }
    }

    /// ASCII letters, any case.
    static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        let v = scalar.value
        return (v >= 0x41 && v <= 0x5A) || (v >= 0x61 && v <= 0x7A)
    }

    /// The engine's word is still a valid prefix (D30): not locked by spelling, and not past
    /// the longest syllable (D33: the engine tracks no letters, `lastShown` is nil).
    static func isValidPrefix(_ engine: VietEngine) -> Bool {
        !engine.isSpellingLocked && engine.lastShown != nil
    }

    /// A character with the engine's word (if any). `settled`: the previous key or click is
    /// old enough for a mismatch to re-sync from any text the app gives (D11).
    mutating func character(
        _ scalar: Unicode.Scalar, selection: NSRange?, settled: Bool = false,
        engine: inout VietEngine, client: some InPlaceClient
    ) -> Outcome {
        var result: Outcome
        let wordBefore = engine.isComposing ? engine.shown : nil
        // Consonant shortcuts (D21) also change the word at its end; a copy tells them from a
        // D4 restore (`producedWord`).
        let engineBefore: VietEngine? =
            engine.options.advanced == .consonantShortcuts && wordBefore != nil
            ? engine : nil
        let tracked = engine.lastShown != nil  // not D33's pass-through state
        let ending: VietEngine? = tracked && VietEngine.endsWord(scalar) ? engine : nil
        let passThroughBefore = tracked ? nil : passThroughWord
        passThroughWord = nil
        let engineAtKey = engine
        let action = engine.handle(scalar)
        switch action {
        case .passThrough:
            if let selection, Self.isOvertyped(selection) {
                result = passOverSelection(scalar, selection: selection)
            } else if let probed = probeFieldEarly(
                adding: TextBuffer([scalar]), word: wordBefore, engine: engine,
                client: client)
            {
                result = probed
            } else {
                result = Outcome(consumed: typeCharacter(scalar, client: client))
                tracker.typedAtCaret(String(Character(scalar)))
                noteKeyAtCaret(
                    scalar, typed: String(Character(scalar)), engineAtKey: engineAtKey,
                    engine: engine)
            }
        case .replace(0, let insert) where selection == nil:
            result =
                probeFieldEarly(adding: insert, word: wordBefore, engine: engine, client: client)
                ?? replace(deleteCount: 0, insert: insert, selection: nil, client: client)
        case .replace(let deleteCount, let insert):
            result = replace(
                deleteCount: deleteCount, insert: insert, selection: selection, client: client,
                word: wordBefore, keyOnWord: tracked ? (engineAtKey, scalar) : nil)
            if let unseenEnd = keyWordAfterUnseenEnd {
                beginWordAfterUnseenEnd(unseenEnd, key: scalar, result: result, engine: &engine)
                return result
            }
            if result.kind == .insert {
                noteKeyAtCaret(
                    scalar, typed: insert.description, engineAtKey: engineAtKey, engine: engine)
            }
            if result.kind == .mismatch, !readUnavailable, let seen = result.attempt?.selection,
                settled || answerShowsKeysTypedSinceAnswer(seen, client: client),
                let resynced = resync(
                    scalar, at: seen, attempt: result.attempt, engine: &engine, client: client)
            {
                return resynced
            }
            if result.kind == .mismatch || result.kind == .unsupported {
                result.consumed = typeAlone(scalar, engine: &engine, client: client)
            }
        }
        if engine.isComposing, engine.lastShown == nil {
            passThroughWord = Self.passThroughWord(
                after: scalar, action: action, word: tracked ? wordBefore : nil,
                before: passThroughBefore)
        }
        if !engine.isComposing {
            if !tracked, VietEngine.endsWord(scalar), engine.options.autoRestore,
                let passThroughBefore,
                !passThroughBefore.isEmpty
            {
                restoredWord = RestoredWord(shown: passThroughBefore)
            }
            noteWordEnded(
                by: scalar, action: action, result: result, word: wordBefore, tracked: tracked,
                engineBefore: engineBefore)
            if result.kind != .mismatch, result.kind != .unsupported, let ending, let wordBefore {
                switch action {
                case .replace(let deleteCount, let insert):
                    restoredDouble = Self.restoredDouble(
                        ending, word: wordBefore, deleteCount: deleteCount,
                        insert: Array(insert.dropLast()))
                    restoredWord = Self.restoredWord(
                        ending, word: wordBefore, deleteCount: deleteCount,
                        insert: Array(insert.dropLast()))
                case .passThrough:
                    restoredWord = Self.restoredWord(
                        ending, word: wordBefore, deleteCount: 0, insert: [])
                }
            }
        }
        return result
    }

    /// The key's answer is a selection the key replaces (N3 "Ngoại lệ gõ đè vùng chọn").
    static func isOvertyped(_ selection: NSRange) -> Bool {
        selection.location != NSNotFound && selection.location >= 0
            && selection.length != NSNotFound && selection.length > 0
    }

    /// N3 "Ngoại lệ gõ đè vùng chọn": the key goes to the app, which replaces the selection
    /// itself, and the next key waits for it as after a ⌫ (`askSelection`). The caret is
    /// followed from the selection's start for the late-answer proof (D11).
    private mutating func passOverSelection(_ scalar: Unicode.Scalar, selection: NSRange) -> Outcome
    {
        typedSinceAnswer = []
        let typed = String(Character(scalar))
        tracker.anchor(at: selection.location)
        tracker.typedAtCaret(typed)
        overtypeNotApplied = KeyNotApplied(
            pending: selection,
            applied: NSRange(location: selection.location + typed.utf16.count, length: 0))
        return Outcome(consumed: false, kind: .overtype)
    }

    /// D11: the app's text is not what the engine thinks and nothing was sent for this key,
    /// so the key starts over alone; whether it is consumed. The caret is forgotten, so the
    /// tracker records nothing.
    mutating func typeAlone(
        _ scalar: Unicode.Scalar, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Bool {
        reset(engine: &engine)
        switch engine.handle(scalar) {
        case .passThrough:
            return typeCharacter(scalar, client: client)
        case .replace(0, let insert):
            insertAtCursor(insert, client: client)
            return true
        case .replace:
            reset(engine: &engine)
            return typeCharacter(scalar, client: client)
        }
    }

    /// The key ended a word (or was punctuation with no word): it is now right before the
    /// caret, unless the replacement failed and nothing is known.
    mutating func noteWordEnded(
        by scalar: Unicode.Scalar, action: Action, result: Outcome,
        word wordBefore: [Unicode.Scalar]?, tracked: Bool,
        engineBefore: VietEngine?
    ) {
        let failed = result.kind == .mismatch || result.kind == .unsupported
        if failed { tracker.invalidate() } else { tracker.endWord() }
        before = failed ? .unknown : .noWord
        checkedLockedWord = false
        if !failed, tracked, undidMarkLetters == nil, let wordBefore,
            let word = Self.producedWord(
                wordBefore, ending: scalar, action: action, engineBefore: engineBefore)
        {
            produced = ProducedWord(word: word)
        }
        undidMarkLetters = nil
    }
}
