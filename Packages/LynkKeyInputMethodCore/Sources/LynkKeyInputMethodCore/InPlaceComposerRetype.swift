import Foundation
import LynkKeyEngine

/// Words this composer remembers past their end, for the keys that follow a ⌫ (D20).
extension InPlaceComposer {
    /// The last word this composer produced, as it was when a word-ending character typed
    /// here ended it (D20 "Từ hệ thống vừa sửa"). Lives for the next key, plus one ⌫ in
    /// between; not set for a word that D4 restored or that ends still showing the letter of
    /// a double key (D26).
    struct ProducedWord: Equatable {
        var word: [Unicode.Scalar]
        /// One ⌫ (over the word-ending character) came after the word.
        var backspaced = false
    }

    /// D20 "Từ D4 vừa khôi phục sau gõ đúp": the engine just before a word end that dropped
    /// a double key's baseline (D4 "Mốc khôi phục"), followed through each ⌫ into the word
    /// the restore left. Lives until any other key or a reset.
    struct RestoredDouble {
        var composition: VietEngine
        /// The restored word as the app shows it, less what ⌫ deleted.
        var shown: [Unicode.Scalar]
        /// Word-ending characters still before the caret.
        var endings: Int
        /// `VietEngine.lettersThroughDroppedDouble` of `composition` at the word end.
        var letters: Int
        /// `VietEngine.droppedDouble` of `composition` at the word end.
        var double: (key: Unicode.Scalar, shown: [Unicode.Scalar])
        /// ⌫ deleted the double key's letter and nothing before it: the next key applies to
        /// `composition`. Deeper, the screen and `composition` no longer hold the same letters.
        /// The double key typed twice must show the word it left again: ⌫ over a letter that
        /// also held an earlier key's mark ("oroo" ⌫, the tone of r) loses that key.
        var released: Bool {
            guard endings == 0, composition.shown.count == letters - 1 else { return false }
            var again = composition
            _ = again.handle(double.key)
            _ = again.handle(double.key)
            return again.shown == double.shown
        }

        /// ⌫ deletes the last word-ending character, else the last character of both the
        /// screen and the composition (D32).
        mutating func backspace() {
            if endings > 0 {
                endings -= 1
            } else if !shown.isEmpty {
                shown.removeLast()
                composition.backspace()
            }
        }
    }

    /// D20 "Gõ lại chữ vừa xoá": a word that a word end left as typed (D4), followed through
    /// each ⌫ into it; forgotten at any key but ⌫ and at a reset.
    struct RestoredWord: Equatable {
        /// What of that word is still before the caret.
        var shown: [Unicode.Scalar]
        /// The letters ⌫ deleted from the end of the restored word, in order.
        var deleted: [Unicode.Scalar] = []
        /// Word-ending characters still before the caret.
        var endings = 1

        mutating func backspace() {
            if endings > 0 {
                endings -= 1
            } else if let last = shown.popLast() {
                deleted.insert(last, at: 0)
            }
        }

        /// `key` types the first letter ⌫ deleted again, right after the word left on screen.
        func isRetyped(by key: Unicode.Scalar) -> Bool {
            endings == 0 && !shown.isEmpty && deleted.first == key
        }
    }

    /// D20 "Gõ lại chữ vừa xoá" past the first key after the ⌫ run, when that key went on the
    /// remembered composition (`RestoredDouble`) or on the word's keys again (`RestoredWord`):
    /// the restored word, the letters ⌫ deleted from it, how many of them the screen holds
    /// typed again (1 after that key, 0 after a ⌫ that took the key back), the word on screen
    /// and the remembered composition as that key found it, if it went on it. Lives for one key.
    struct FirstRetypedKey {
        var word: [Unicode.Scalar]
        var deleted: [Unicode.Scalar]
        var typed: Int
        var composed: [Unicode.Scalar]
        var double: RestoredDouble?

        /// `key` types the next deleted letter again.
        func isRetyped(by key: Unicode.Scalar) -> Bool {
            typed < deleted.count && deleted[typed] == key
        }
    }

    // MARK: - D20 "Từ hệ thống vừa sửa"

    /// The word left in the app when `key`, a word-ending character, ended `word` with
    /// `action`; nil when the key is not printable or D4 restored the word. `engineBefore`:
    /// the engine before the key when consonant shortcuts (D21) are on, to tell an expansion
    /// from a restore.
    static func producedWord(
        _ word: [Unicode.Scalar], ending key: Unicode.Scalar, action: Action,
        engineBefore: VietEngine?
    ) -> [Unicode.Scalar]? {
        guard !KeyRouter.isControlOrFunctionKey(key) else { return nil }
        switch action {
        case .passThrough:
            return word
        case .replace(let deleteCount, let insert):
            guard insert.last == key, deleteCount <= word.count else { return nil }
            // A D4 restore, unless the same engine without consonant shortcuts leaves the
            // word as it is (then a D21 expansion changed it).
            guard var plain = engineBefore else { return nil }
            plain.options.advanced = .off
            guard case .passThrough = plain.endWord() else { return nil }
            return Array(word.dropLast(deleteCount)) + insert.dropLast()
        }
    }

    /// D26 seen from the text: the key removed a mark and put its own letter at the end
    /// ("cả" + r → "car"). No other key does both.
    static func undidMark(before: [Unicode.Scalar], after: [Unicode.Scalar], key: Unicode.Scalar)
        -> Bool
    {
        guard let last = after.last,
            String(Character(last)).lowercased() == String(Character(key)).lowercased()
        else { return false }
        return markCount(after) < markCount(before)
    }

    /// Marks in `word`: combining marks once decomposed, and the stroke of đ.
    static func markCount(_ word: [Unicode.Scalar]) -> Int {
        var count = 0
        for scalar in word {
            if scalar == "đ" || scalar == "Đ" {
                count += 1
                continue
            }
            for part in String(Character(scalar)).decomposedStringWithCanonicalMapping
                .unicodeScalars
            where part.properties.generalCategory == .nonspacingMark {
                count += 1
            }
        }
        return count
    }

    /// `shown`, the word read before the caret, is what `key` makes of `own` (the word this
    /// composer produced), ignoring case, and is not `own` itself: the system already changed
    /// the word the way this key would. Engine only, no client call.
    static func isSystemFix(
        _ shown: [Unicode.Scalar], of own: [Unicode.Scalar], key: Unicode.Scalar,
        options: EngineOptions
    ) -> Bool {
        let read = string(shown).precomposedStringWithCanonicalMapping
        let mine = string(own)
        guard read != mine else { return false }
        var probe = VietEngine(options: options)
        guard probe.seed(displayed: own), case .replace = probe.handle(key) else { return false }
        return string(probe.shown).lowercased() == read.lowercased()
    }

    private static func string(_ scalars: [Unicode.Scalar]) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    /// D20 "Từ D4 vừa khôi phục sau gõ đúp": the key applies to the remembered composition
    /// instead of the restored word on screen when the result is a valid prefix (D30), in
    /// one replacement of that word; the word restores from the text read (D4 "Mốc khôi
    /// phục"). nil: the key goes on as after any ⌫.
    mutating func applyToRestoredDouble(
        _ remembered: RestoredDouble, _ scalar: Unicode.Scalar,
        selection: NSRange, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        var composition = remembered.composition
        composition.restoreFromAppText(remembered.shown)
        _ = composition.handle(scalar)
        guard composition.isComposing, Self.isValidPrefix(composition) else { return nil }
        engine = composition
        keySeededWord = remembered.shown
        noteSeeded(remembered.shown, engine: engine)
        let outcome = applySeededKey(
            scalar, action: engine.replacement(of: remembered.shown, typed: scalar),
            word: remembered.shown, selection: selection, engine: &engine,
            client: client)
        if let restored = keyRestoredWord, restored.shown == remembered.shown {
            rememberRetyped(
                FirstRetypedKey(
                    word: restored.shown, deleted: restored.deleted, typed: 0, composed: [],
                    double: remembered), engine: engine)
        }
        return outcome
    }

    /// D20 "Gõ lại chữ vừa xoá" past the first key: this key types the next deleted letter
    /// again (the first one when a ⌫ took the first key back), so the typist is typing the
    /// word's own keys: the word on screen becomes what a fresh engine makes of the restored
    /// word and the deleted letters typed again ("defender␣⌫⌫⌫er" → "defender", not "đển").
    /// nil: as usual.
    mutating func retypeDeletedLetters(
        _ retype: FirstRetypedKey, _ scalar: Unicode.Scalar,
        engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        guard retype.word.allSatisfy({ $0.isASCII }) else { return nil }
        var again = VietEngine(options: engine.options)
        var target: [Unicode.Scalar] = []
        for key in retype.word + retype.deleted.prefix(retype.typed) + [scalar] {
            switch again.handle(key) {
            case .passThrough:
                target.append(key)
            case .replace(let deleteCount, let insert):
                guard deleteCount <= target.count else { return nil }
                target.removeLast(deleteCount)
                target.append(contentsOf: insert)
            }
        }
        guard again.isComposing, target.count <= TextBuffer.capacity else { return nil }
        if again.lastShown == nil {
            passThroughWord = target
        }
        let outcome = replaceComposed(
            retype.composed, with: target, scalar, by: again, engine: &engine,
            client: client)
        if retype.typed == 0 { rememberRetyped(retype, engine: engine) }
        return outcome
    }

    /// The key right after a ⌫ that took back the key the remembered composition took: it goes
    /// as that key did, on the composition, so the pair leaves the word as if neither was typed
    /// ("nhaamff␣⌫⌫f⌫f" → "nhầm"). nil: the result is not a valid prefix (D30).
    mutating func reapplyToRestoredDouble(
        _ retype: FirstRetypedKey, _ double: RestoredDouble,
        _ scalar: Unicode.Scalar, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        var composition = double.composition
        composition.restoreFromAppText(double.shown)
        _ = composition.handle(scalar)
        guard composition.isComposing, Self.isValidPrefix(composition) else { return nil }
        let target = composition.shown
        let outcome = replaceComposed(
            retype.composed, with: target, scalar, by: composition, engine: &engine,
            client: client)
        if retype.deleted.first == scalar { rememberRetyped(retype, engine: engine) }
        return outcome
    }

    /// The key right after a ⌫ that took the first key back, when it neither goes on the
    /// remembered composition nor types the first deleted letter again: it goes as the first
    /// key after the ⌫ run would on the restored word ("defender␣⌫⌫⌫e⌫a" → "defenda", as
    /// "defender␣⌫⌫⌫a"), the word on screen replaced without a read. As there: the key joins
    /// the word as D20 seeds it, a word that is not Vietnamese takes the key unchanged, and a
    /// key that does not join (exception (a) included) or ends the word follows it.
    mutating func firstKeyAgain(
        _ retype: FirstRetypedKey, _ scalar: Unicode.Scalar,
        engine: inout VietEngine, client: some InPlaceClient
    ) -> Outcome {
        let word = retype.word
        var next = VietEngine(options: engine.options)
        var target = word + [scalar]
        if VietEngine.endsWord(scalar) {
            let outcome = replaceComposed(
                retype.composed, with: target, scalar, by: next, engine: &engine,
                client: client)
            engine.reset()
            return outcome
        }
        let rule: SeedRule =
            Self.isMarkKey(scalar, method: engine.options.inputMethod) ? .mark : .letter
        if next.seed(displayed: word) {
            let lockedBefore = next.isSpellingLocked
            let action = next.handle(scalar)
            if Self.keyJoins(
                scalar, word: word, action: action, rule: rule, lockedBefore: lockedBefore,
                validPrefix: Self.isValidPrefix(next))
            {
                switch action {
                case .passThrough:
                    target = word + [scalar]
                case .replace(let deleteCount, let insert):
                    guard deleteCount <= word.count else { break }
                    target = word.dropLast(deleteCount) + Array(insert)
                }
                // D33: the engine lets the rest of the word through and shows none of it.
                if next.lastShown == nil { passThroughWord = target }
                return replaceComposed(
                    retype.composed, with: target, scalar, by: next, engine: &engine,
                    client: client)
            }
            next.reset()
            _ = next.handle(scalar)
            target = word + next.shown
        } else {
            next.seedOverflow(shown: word.count)
            _ = next.handle(scalar)
            passThroughWord = target
        }
        return replaceComposed(
            retype.composed, with: target, scalar, by: next, engine: &engine, client: client)
    }

    /// The screen still shows what the ⌫ after the first retyped key left.
    func showsRetyped(_ retype: FirstRetypedKey, engine: VietEngine) -> Bool {
        engine.isComposing ? engine.shown == retype.composed : retype.composed.isEmpty
    }

    /// Return or Tab right after a ⌫ that took the first key back ends the restored word as the
    /// ⌫ run left it, as if the key and ⌫ were never typed ("defender␣⌫⌫⌫e⌫⏎" → "defend⏎"): the
    /// word on screen replaced without a read, and the key goes to the app. A field that
    /// selects then types keeps the word as shown, as D4 does there.
    mutating func endTakenBack(
        _ retype: FirstRetypedKey, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome {
        engine.reset()
        if field.classification == .selectsThenTypes {
            var skipped = Outcome()
            skipped.restoreSkipped = true
            return skipped
        }
        let kept = zip(retype.composed, retype.word).prefix { $0 == $1 }.count
        var result = replace(
            deleteCount: retype.composed.count - kept,
            insert: TextBuffer(retype.word.dropFirst(kept)),
            selection: nil, client: client, word: retype.composed)
        result.consumed = false
        return result
    }

    /// Remembers that the screen holds the first deleted letter typed again, so the next key
    /// may type the second or a ⌫ take it back.
    private mutating func rememberRetyped(_ retype: FirstRetypedKey, engine: VietEngine) {
        guard engine.isComposing, engine.lastShown != nil else { return }
        var again = retype
        again.typed = 1
        again.composed = engine.shown
        firstRetypedKey = again
    }

    /// Replaces `composed`, the word on screen, with `target`, the word of `new`, which the
    /// engine takes: in one replacement, or the key typed at the caret when that is all it adds.
    private mutating func replaceComposed(
        _ composed: [Unicode.Scalar], with target: [Unicode.Scalar],
        _ scalar: Unicode.Scalar, by new: VietEngine,
        engine: inout VietEngine, client: some InPlaceClient
    ) -> Outcome {
        let kept = zip(composed, target).prefix { $0 == $1 }.count
        let deleteCount = composed.count - kept
        engine = new
        noteSeeded(target, engine: engine)
        if deleteCount == 0 && Array(target.dropFirst(kept)) == [scalar] {
            tracker.typedAtCaret(String(Character(scalar)))
            return Outcome(consumed: typeCharacter(scalar, client: client))
        }
        var result = replace(
            deleteCount: deleteCount, insert: TextBuffer(target.dropFirst(kept)), selection: nil,
            client: client, word: composed)
        if result.kind == .mismatch || result.kind == .unsupported {
            result.consumed = typeAlone(scalar, engine: &engine, client: client)
        }
        return result
    }

    /// D20 "Gõ lại chữ vừa xoá": the restored `word` left on screen is its own keys (D4), so
    /// the key goes on as if every key were typed again: a fresh engine takes the word and the
    /// key, in one replacement of the word ("ddungsg␣⌫⌫⌫s" → "đúng"; "their␣⌫⌫⌫i" → "thei").
    /// nil: the word is not keys; the key goes on as after any ⌫.
    mutating func retypeRestoredWord(
        _ word: [Unicode.Scalar], _ scalar: Unicode.Scalar,
        selection: NSRange, engine: inout VietEngine,
        client: some InPlaceClient
    ) -> Outcome? {
        guard word.allSatisfy({ $0.isASCII }) else { return nil }
        var again = VietEngine(options: engine.options)
        for key in word { _ = again.handle(key) }
        _ = again.handle(scalar)
        guard again.isComposing else { return nil }
        // D33: past the longest syllable every key goes in unchanged.
        guard again.lastShown != nil else {
            return continueForeignWord(
                word, scalar, location: selection.location, engine: &engine, client: client)
        }
        engine = again
        keySeededWord = word
        noteSeeded(word, engine: engine)
        let outcome = applySeededKey(
            scalar, action: engine.replacement(of: word, typed: scalar), word: word,
            selection: selection, engine: &engine, client: client)
        if let restored = keyRestoredWord {
            rememberRetyped(
                FirstRetypedKey(
                    word: word, deleted: restored.deleted, typed: 0, composed: [], double: nil),
                engine: engine)
        }
        return outcome
    }

    /// What to remember when a word end with `deleteCount` and `insert` (the word's part,
    /// without the ending character) restored `ending`'s word past a double key; nil
    /// otherwise.
    static func restoredDouble(
        _ ending: VietEngine, word: [Unicode.Scalar], deleteCount: Int,
        insert: [Unicode.Scalar]
    ) -> RestoredDouble? {
        guard let letters = ending.lettersThroughDroppedDouble, let double = ending.droppedDouble,
            deleteCount <= word.count
        else { return nil }
        let shown = Array(word.dropLast(deleteCount)) + insert
        guard !shown.isEmpty else { return nil }
        return RestoredDouble(
            composition: ending, shown: shown, endings: 1, letters: letters, double: double)
    }

    /// `passThroughWord` after `scalar` and the engine's `action` on it. `word`: the word shown
    /// before the key when the engine tracked it, so the key started the pass-through state.
    static func passThroughWord(
        after scalar: Unicode.Scalar, action: Action, word: [Unicode.Scalar]?,
        before: [Unicode.Scalar]?
    ) -> [Unicode.Scalar]? {
        var next: [Unicode.Scalar]
        if let word {
            switch action {
            case .replace(let deleteCount, let insert):
                guard deleteCount <= word.count else { return nil }
                next = Array(word.dropLast(deleteCount)) + Array(insert)
            case .passThrough:
                next = word + [scalar]
            }
        } else {
            guard let before, case .passThrough = action else { return nil }
            next = before + [scalar]
        }
        return next.count <= passThroughWordLimit ? next : nil
    }

    /// What to remember when a word end with `deleteCount` and `insert` (the word's part,
    /// without the ending character) left `ending`'s word as typed (D4); nil otherwise.
    static func restoredWord(
        _ ending: VietEngine, word: [Unicode.Scalar], deleteCount: Int,
        insert: [Unicode.Scalar]
    ) -> RestoredWord? {
        guard ending.wordEndRestores, deleteCount <= word.count else { return nil }
        let shown = Array(word.dropLast(deleteCount)) + insert
        return shown.isEmpty ? nil : RestoredWord(shown: shown)
    }
}
