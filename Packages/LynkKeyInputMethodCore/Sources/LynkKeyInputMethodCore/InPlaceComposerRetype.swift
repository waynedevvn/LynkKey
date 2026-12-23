import Foundation
import LynkKeyEngine

/// Words this composer remembers past their end, for the keys that follow a ⌫ (D20). What the
/// next key makes of them is decided by `RestoredDouble`, `RestoredWord` and `FirstRetypedKey` of
/// the engine.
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
        guard let composition = remembered.composition(after: scalar) else { return nil }
        engine = composition
        keySeededWord = remembered.shown
        noteSeeded(remembered.shown, engine: engine)
        let outcome = applySeededKey(
            scalar, action: engine.replacement(of: remembered.shown, typed: scalar),
            word: remembered.shown, selection: selection, engine: &engine,
            client: client)
        if let restored = keyRestoredWord, restored.shown == remembered.shown {
            rememberRetyped(restored, double: remembered, engine: engine)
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
        guard let (again, target) = retype.retyping(scalar, options: engine.options) else {
            return nil
        }
        if again.lastShown == nil {
            passThroughWord = target
        }
        let outcome = replaceComposed(
            retype.composed, with: target, scalar, by: again, engine: &engine,
            client: client)
        if retype.typed == 0 { rememberRetypedAgain(retype, engine: engine) }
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
        guard let composition = double.composition(after: scalar) else { return nil }
        let target = composition.shown
        let outcome = replaceComposed(
            retype.composed, with: target, scalar, by: composition, engine: &engine,
            client: client)
        if retype.deleted.first == scalar { rememberRetypedAgain(retype, engine: engine) }
        return outcome
    }

    /// The key right after a ⌫ that took the first key back, when it neither goes on the
    /// remembered composition nor types the first deleted letter again
    /// (`FirstRetypedKey.startingOver`): the word on screen replaced without a read.
    mutating func firstKeyAgain(
        _ retype: FirstRetypedKey, _ scalar: Unicode.Scalar,
        engine: inout VietEngine, client: some InPlaceClient
    ) -> Outcome {
        let (next, target) = retype.startingOver(with: scalar, options: engine.options)
        // D33: the engine lets the rest of the word through and shows none of it.
        if next.isComposing, next.lastShown == nil { passThroughWord = target }
        let outcome = replaceComposed(
            retype.composed, with: target, scalar, by: next, engine: &engine, client: client)
        if VietEngine.endsWord(scalar) { engine.reset() }
        return outcome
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
    private mutating func rememberRetyped(
        _ restored: RestoredWord, double: RestoredDouble?, engine: VietEngine
    ) {
        guard engine.isComposing, engine.lastShown != nil else { return }
        firstRetypedKey = FirstRetypedKey(
            word: restored.shown, deleted: restored.deleted, composed: engine.shown,
            double: double)
    }

    /// The same after a ⌫ took that letter back once.
    private mutating func rememberRetypedAgain(_ retype: FirstRetypedKey, engine: VietEngine) {
        guard engine.isComposing, engine.lastShown != nil else { return }
        var again = retype
        again.typeAgain(showing: engine.shown)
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
            rememberRetyped(restored, double: nil, engine: engine)
        }
        return outcome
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
}
