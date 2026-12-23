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

        static let pass = Edit(isConsumed: false)
    }

    public var options: PackedOptions {
        didSet { engine.options = options.engine }
    }
    private var engine: VietEngine
    /// What the composition shows.
    public private(set) var text: [Unicode.Scalar] = []
    /// The word outgrew the composition (D33): the rest goes in as typed until it ends.
    private var isDetached = false

    /// Longer than any word the engine changes.
    static let longest = VietEngine.rawCapacity

    public init(options: PackedOptions = PackedOptions()) {
        self.options = options
        engine = VietEngine(options: options.engine)
    }

    public var isComposing: Bool { !text.isEmpty }

    /// Whether `key` would be consumed, without a change to anything.
    public func wants(_ key: Unicode.Scalar) -> Bool {
        if isComposing { return true }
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
        if isDetached {
            _ = engine.handle(key)
            if !engine.isComposing { isDetached = false }
            return .pass
        }
        guard isComposing else {
            guard startsWord(key) else {
                engine.reset()
                return .pass
            }
            return start(key, before: before())
        }
        apply(engine.handle(key), key)
        if !engine.isComposing { return end() }
        if text.count > Self.longest {
            defer { isDetached = true }
            return end(keepingEngine: true)
        }
        return Edit(isConsumed: true, text: text)
    }

    /// Return, Tab and whatever else the app is to get after the word ended as with a space.
    public mutating func endWord() -> Edit {
        guard isComposing else {
            forget()
            return .pass
        }
        apply(engine.endWord(), nil)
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
        guard isComposing else {
            forget()
            return .pass
        }
        text.removeLast()
        engine.backspace()
        if text.isEmpty || !engine.isComposing { return end() }
        return Edit(isConsumed: true, text: text)
    }

    // MARK: - Helpers

    private mutating func forget() {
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

    /// The first key of a word, or one that goes on with the word already before the caret (D20).
    private mutating func start(_ key: Unicode.Scalar, before: [Unicode.Scalar]) -> Edit {
        let written = Array(
            before.reversed().prefix { !VietEngine.endsWord($0) }.reversed())
        guard options.marksTypedWords, !written.isEmpty else { return startNew(key) }
        // (b) of D20: a word that is not Vietnamese gets its letters as they are.
        guard engine.seed(displayed: written), !engine.isSpellingLocked else {
            engine.reset()
            return .pass
        }
        let action = engine.handle(key)
        var joins = !engine.isSpellingLocked && engine.isComposing
        if case .passThrough = action {
            // (a) of D20: a capital after a small letter begins a word.
            if let last = written.last, last.properties.isLowercase, key.properties.isUppercase {
                joins = false
            }
        }
        // (c) of D20.
        guard joins else { return startNew(key) }
        text = written
        apply(action, key)
        return Edit(
            isConsumed: true, taken: written.reduce(0) { $0 + ($1.value > 0xFFFF ? 2 : 1) },
            text: text)
    }

    private mutating func startNew(_ key: Unicode.Scalar) -> Edit {
        engine.reset()
        apply(engine.handle(key), key)
        return Edit(isConsumed: true, text: text)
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
