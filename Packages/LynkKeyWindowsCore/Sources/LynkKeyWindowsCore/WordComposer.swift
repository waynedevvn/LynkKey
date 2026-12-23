import LynkKeyEngine

/// The word being typed in a Windows app: a composition of the Text Services Framework, which the
/// app shows in place and takes as its own text once the word ends.
///
/// The text service asks `wants` first, then sends the key and carries out the `Edit`.
public struct WordComposer {
    /// What to do in the app for one key.
    public struct Edit: Equatable, Sendable {
        /// The key goes no further than Lynk Key.
        public var isConsumed: Bool
        /// UTF-16 units before the caret that become part of the composition (D20).
        public var taken = 0
        /// The new text of the composition; nil leaves it alone.
        public var text: [Unicode.Scalar]?
        /// The composition ends: its text belongs to the app.
        public var ends = false

        public static let pass = Edit(isConsumed: false)
    }

    public var options: PackedOptions {
        didSet { engine.options = options.engine }
    }
    private var engine: VietEngine
    /// What the composition shows.
    public private(set) var text: [Unicode.Scalar] = []
    /// The word outgrew the composition (D33): the rest goes in as typed until it ends.
    private var isDetached = false

    // What D20 remembers of the word that just ended, for the keys after a ⌫ into it.
    private var restoredDouble: RestoredDouble?
    private var restoredWord: RestoredWord?
    private var firstRetyped: FirstRetypedKey?
    /// ⌫ came since that word ended. How many is read from the text: Windows may announce one key
    /// more than once.
    private var wentBack = false

    /// Longer than any word the engine changes.
    static let longest = VietEngine.rawCapacity

    public init(options: PackedOptions = PackedOptions()) {
        self.options = options
        engine = VietEngine(options: options.engine)
    }

    public var isComposing: Bool { !text.isEmpty }

    /// ⌫ just took back the first key typed again into a word, and all there was on screen with
    /// it: the next key brings that word back (D20 "Gõ lại chữ vừa xoá").
    private var tookBackWholeWord: Bool {
        !isComposing && firstRetyped.map { $0.typed == 0 && $0.composed.isEmpty } == true
    }

    /// Whether Return or Tab changes the app's text first.
    public var wantsEndOfWord: Bool { isComposing || tookBackWholeWord }

    /// Whether `key` would be consumed, without a change to anything.
    public func wants(_ key: Unicode.Scalar) -> Bool {
        if isComposing || tookBackWholeWord { return true }
        return !isDetached && startsWord(key)
    }

    /// VNI's digits mark a word and start none.
    private func startsWord(_ key: Unicode.Scalar) -> Bool {
        !VietEngine.endsWord(key) && key.value >= 0x20 && key.value != 0x7F
    }

    /// One character.
    ///
    /// - Parameter before: the text right before the caret, asked only when a word may start; empty
    ///   when the app does not tell.
    public mutating func type(
        _ key: Unicode.Scalar, before: () -> [Unicode.Scalar]
    ) -> Edit {
        let double = wentBack ? restoredDouble : nil
        let word = wentBack ? restoredWord : nil
        let retype = firstRetyped
        forgetEndedWord()
        if isDetached {
            _ = engine.handle(key)
            if !engine.isComposing { isDetached = false }
            return .pass
        }
        if let retype, retype.composed == text, let edit = goOn(retype, with: key) { return edit }
        guard isComposing else {
            guard startsWord(key) else {
                engine.reset()
                return .pass
            }
            return start(key, before: before(), double: double, word: word)
        }
        let ending = engine
        let action = engine.handle(key)
        apply(action, key)
        if !engine.isComposing {
            remember(ending, action, isKeyIncluded: true)
            return end()
        }
        return composed()
    }

    /// Return, Tab and whatever else the app is to get after the word ended as with a space.
    public mutating func endWord() -> Edit {
        // The key a ⌫ took back leaves no trace (D20): the word ends as that ⌫ run left it.
        if let retype = firstRetyped, retype.typed == 0, retype.composed == text {
            text = retype.word
            forgetEndedWord()
            var edit = end()
            edit.isConsumed = false
            return edit
        }
        forgetEndedWord()
        guard isComposing else {
            forget()
            return .pass
        }
        let ending = engine
        let action = engine.endWord()
        apply(action, nil)
        remember(ending, action, isKeyIncluded: false)
        var edit = end()
        edit.isConsumed = false
        return edit
    }

    /// The word stays as shown (D4): an arrow, a click, a shortcut, another field.
    public mutating func leave() -> Edit {
        defer { forget() }
        return Edit(isConsumed: false, ends: isComposing)
    }

    public mutating func backspace() -> Edit {
        var retype = firstRetyped
        firstRetyped = nil
        guard isComposing else {
            wentBack = true
            engine.reset()
            isDetached = false
            return .pass
        }
        forgetEndedWord()
        let isWhole = retype?.typed == 1 && retype?.composed == text
        text.removeLast()
        engine.backspace()
        if isWhole, engine.isComposing || text.isEmpty {
            retype?.takeBack(leaving: text)
            firstRetyped = retype
        }
        if text.isEmpty || !engine.isComposing { return end() }
        return Edit(isConsumed: true, text: text)
    }

    // MARK: - Helpers

    private mutating func forgetEndedWord() {
        restoredDouble = nil
        restoredWord = nil
        firstRetyped = nil
        wentBack = false
    }

    private mutating func forget() {
        forgetEndedWord()
        engine.reset()
        text.removeAll()
        isDetached = false
    }

    private mutating func end(keepingEngine: Bool = false) -> Edit {
        let edit = Edit(isConsumed: true, text: text, ends: true)
        text.removeAll()
        if !keepingEngine { engine.reset() }
        return edit
    }

    /// The composition after a key that did not end the word.
    private mutating func composed(taken: Int = 0) -> Edit {
        var edit = Edit(isConsumed: true, taken: taken, text: text)
        if text.count > Self.longest {
            edit.ends = true
            text.removeAll()
            isDetached = true
        }
        return edit
    }

    /// What D20 keeps of the word `ending` had when `action` ended it.
    private mutating func remember(_ ending: VietEngine, _ action: Action, isKeyIncluded: Bool) {
        guard ending.lastShown != nil else {
            // Past the longest syllable (D33) the word is what the composition shows.
            let word = text.dropLast(isKeyIncluded ? 1 : 0)
            if options.engine.autoRestore, !word.isEmpty {
                restoredWord = RestoredWord(shown: Array(word))
            }
            return
        }
        switch action {
        case .passThrough:
            restoredWord = RestoredWord(ending, word: ending.shown, deleteCount: 0, insert: [])
        case .replace(let deleteCount, let insert):
            let letters = Array(insert.dropLast(isKeyIncluded ? 1 : 0))
            restoredDouble = RestoredDouble(
                ending, word: ending.shown, deleteCount: deleteCount, insert: letters)
            restoredWord = RestoredWord(
                ending, word: ending.shown, deleteCount: deleteCount, insert: letters)
        }
    }

    /// The key after the first deleted letter typed again, or after a ⌫ that took it back. nil:
    /// the key goes on as in any word.
    private mutating func goOn(_ retype: FirstRetypedKey, with key: Unicode.Scalar) -> Edit? {
        if retype.typed == 0, let composition = retype.double?.composition(after: key) {
            return show((composition, composition.shown), retype: retype, key)
        }
        if retype.isRetyped(by: key),
            retype.typed > 0 || !VietEngine.startsNewWord(key, after: retype.word),
            let word = retype.retyping(key, options: options.engine)
        {
            return show(word, retype: retype, key)
        }
        guard retype.typed == 0 else { return nil }
        return show(retype.startingOver(with: key, options: options.engine), retype: nil, key)
    }

    private mutating func show(
        _ word: FirstRetypedKey.Word, retype: FirstRetypedKey?, _ key: Unicode.Scalar
    ) -> Edit {
        (engine, text) = word
        if !engine.isComposing { return end() }
        if var retype, retype.typed == 0, retype.deleted.first == key, engine.lastShown != nil {
            retype.typeAgain(showing: text)
            firstRetyped = retype
        }
        return composed()
    }

    /// The first key of a word, or one that goes on with the word already before the caret (D20).
    private mutating func start(
        _ key: Unicode.Scalar, before: [Unicode.Scalar], double: RestoredDouble?,
        word: RestoredWord?
    ) -> Edit {
        let written = Array(
            before.reversed().prefix { !VietEngine.endsWord($0) }.reversed())
        guard options.marksTypedWords, !written.isEmpty else { return startNew(key) }
        let taken = written.reduce(0) { $0 + ($1.value > 0xFFFF ? 2 : 1) }
        var (double, word) = (double, word)
        // The word-ending character, then every letter that is gone.
        double?.backspace()
        word?.backspace()
        while let one = double, one.shown.count > written.count { double?.backspace() }
        while let one = word, one.shown.count > written.count { word?.backspace() }
        if word?.shown != written || word?.isRetyped(by: key) != true { word = nil }
        if let double, double.shown == written, double.released,
            let composition = double.composition(after: key)
        {
            engine = composition
            text = composition.shown
            if let word { rememberRetyped(word, double: double) }
            return composed(taken: taken)
        }
        // The word's own keys, typed again. Exception (a) of D20 wins.
        if let word, written.allSatisfy(\.isASCII), !VietEngine.startsNewWord(key, after: written) {
            var again = VietEngine(options: options.engine)
            for letter in written { _ = again.handle(letter) }
            _ = again.handle(key)
            if again.isComposing {
                engine = again
                text = again.lastShown == nil ? written + [key] : again.shown
                rememberRetyped(word, double: nil)
                return composed(taken: taken)
            }
        }
        // (b) of D20: a word that is not Vietnamese gets its letters as they are.
        guard engine.seed(displayed: written), !engine.isSpellingLocked else {
            engine.reset()
            return .pass
        }
        let action = engine.handle(key)
        guard engine.isComposing,
            engine.joins(key, to: written, action: action, lockedBefore: false)
        else { return startNew(key) }
        text = written
        apply(action, key)
        return composed(taken: taken)
    }

    private mutating func rememberRetyped(_ word: RestoredWord, double: RestoredDouble?) {
        guard engine.lastShown != nil else { return }
        firstRetyped = FirstRetypedKey(
            word: word.shown, deleted: word.deleted, composed: text, double: double)
    }

    private mutating func startNew(_ key: Unicode.Scalar) -> Edit {
        engine.reset()
        apply(engine.handle(key), key)
        return composed()
    }

    private mutating func apply(_ action: Action, _ key: Unicode.Scalar?) {
        switch action {
        case .passThrough:
            if let key { text.append(key) }
        case .replace(let deleteCount, let insert):
            text.removeLast(min(deleteCount, text.count))
            text.append(contentsOf: insert)
        }
    }
}
