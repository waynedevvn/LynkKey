// Lynk Key's Vietnamese input engine. Hot path rules: docs/internal/Architecture.md, section
// "LynkKeyEngine". For the word being typed it keeps `word` (letters, modifiers, one tone),
// `screen` (what the app shows) and the restore texts of D4 "Mốc khôi phục": `raw` from
// the newest baseline (the word's start, or the text shown after a double key, a Backspace
// or a seed) plus the keys typed since, and `replaced` from the baselines a double key
// replaced. Each key updates `word`, renders it and diffs against `screen`.

public struct VietEngine: Sendable {
    /// Restore-baseline capacity: room for a 7-letter word (D33) at about 3 keys per
    /// letter, plus the word-ending key, in one `TextBuffer`. More keys count as an
    /// over-long word (D33).
    public static let rawCapacity = TextBuffer.capacity - 1

    public var options: EngineOptions

    var word = Word()
    var screen = TextBuffer()
    var raw = TextBuffer()
    var replaced = ReplacedBaselines()
    /// When a double key (D26) set the baseline `raw` starts from: the letters up to and
    /// including the one that key left. 0 for the word's start, a Backspace or a seed.
    var rawDoubleLetters = 0
    /// The double key that set `rawDoubleLetters`, and the length of `raw` it left.
    var rawDoubleKey: UInt32 = 0
    var rawDoubleLength = 0
    /// D26: transforms stay off until the word ends or ⌫ leaves fewer than
    /// `doubleLetters` letters.
    var lockedByDouble = false
    /// D26: letters up to and including the one the double key left ("ww" → "w").
    var doubleLetters = 0
    /// D30: the word is no longer a prefix of a valid syllable.
    var lockedBySpelling = false
    /// D33: the word grew past 7 letters; every key goes in unchanged until it ends.
    var overflow = false
    /// D33: letters the app shows for the overflowed word; ⌫ to zero ends the state.
    var overflowShown = 0
    /// D18: keeps a hostile count or an endless word from overflowing `overflowShown`.
    static let overflowShownLimit = 1 << 20
    /// D4 "Chữ kéo dài": how many letters `screen` has after the syllable in `word`, all its last
    /// one again. 0 for any other word.
    var stretch = 0
    /// D20: the next key is the first one after `seed(displayed:)`.
    var seedPending = false

    public init(options: EngineOptions = EngineOptions()) {
        self.options = options
    }

    /// Whether the engine is tracking a word.
    public var isComposing: Bool { word.count > 0 || overflow }

    /// The last scalar of the word as the engine believes it is shown; nil when no
    /// word is tracked or after D33 overflow.
    public var lastShown: Unicode.Scalar? {
        guard !overflow, screen.count > 0 else { return nil }
        return screen[screen.count - 1]
    }

    /// `lockedBySpelling` outside D33 overflow: keys go in unchanged until the word ends.
    public var isSpellingLocked: Bool { lockedBySpelling && !overflow }

    /// The word as the engine believes it is shown (empty when no word is tracked).
    public var shown: [Unicode.Scalar] {
        (0..<screen.count).map { screen[$0] }
    }

    /// Forget the current word without restoring anything (D4): arrows, Esc, mouse
    /// clicks, ⌘/⌃/⌥ shortcuts, focus changes.
    public mutating func reset() {
        word = Word()
        screen.removeAll()
        raw.removeAll()
        replaced.removeAll()
        rawDoubleLetters = 0
        lockedByDouble = false
        doubleLetters = 0
        lockedBySpelling = false
        overflow = false
        overflowShown = 0
        stretch = 0
        seedPending = false
    }

    // MARK: - Keys

    /// Handles one typed character (already translated by the keyboard layout).
    ///
    /// - Letters and digits extend the word.
    /// - Any other printable character (Space, Return, Tab, punctuation, symbols) ends
    ///   the word (D4): the word is restored or expanded if needed and the character is
    ///   included in the replacement text.
    /// - Control characters and function-key characters reset without restoring.
    public mutating func handle(_ key: Unicode.Scalar) -> Action {
        let v = key.value
        if (v < 0x20 && v != 0x09 && v != 0x0A && v != 0x0D) || v == 0x7F
            || (v >= 0xF700 && v <= 0xF8FF)
        {
            reset()
            return .passThrough
        }
        guard let info = Letters.decompose(v) else {
            return finishWord(appending: v)
        }
        if overflow {
            if overflowShown < VietEngine.overflowShownLimit { overflowShown += 1 }
            return .passThrough
        }
        return handleLetter(v, info)
    }

    /// Ends the word like `handle` with a boundary character, without inserting one, for
    /// keys the IMK layer passes to the app (Return, Tab).
    public mutating func endWord() -> Action {
        finishWord(appending: nil)
    }

    /// Backspace (D32): the app deletes the last character shown, so the engine drops
    /// that letter and leaves the rest as shown; nothing is replaced. The text shown
    /// becomes the restore baseline.
    public mutating func backspace() {
        if overflow {
            overflowShown -= 1
            if overflowShown <= 0 { reset() }
            return
        }
        if stretch > 0 { return shortenStretch() }
        if word.count == 0 || screen != render(word) {
            // A seeded word still in the app's decomposed text: Delete may take a
            // letter whole or mark by mark, so the next key reads the word again (D20).
            reset()
            return
        }
        seedPending = false
        word.removeLast()
        lockedBySpelling = !isValid(word, .prefix)
        screen = render(word)
        raw = screen
        replaced.removeAll()
        rawDoubleLetters = 0
        if word.count < doubleLetters { lockedByDouble = false }
        if word.count == 0 { reset() }
    }

    /// D20: starts a word from the text right before the cursor, read as letters, and
    /// makes it the restore baseline; then pass the key to `handle`.
    ///
    /// Accepts NFC or NFD text. Returns false and stays empty when the engine cannot track
    /// the text (non-letters, unknown letters such as "i\u{302}", more than 7 letters).
    @discardableResult
    public mutating func seed<S: Sequence>(displayed: S) -> Bool where S.Element == Unicode.Scalar {
        reset()
        var w = Word()
        var shown = TextBuffer()
        for scalar in displayed {
            let v = scalar.value
            if shown.length >= VietEngine.rawCapacity {
                reset()
                return false
            }
            if let mark = Letters.combiningMark(v) {
                guard w.count > 0 else {
                    reset()
                    return false
                }
                let last = w.count - 1
                if mark.tone != Tone.none {
                    if w.tone != Tone.none || !w.isVowel(last) {
                        reset()
                        return false
                    }
                    w.tone = mark.tone
                    w.tonePos = last
                } else {
                    if w.mod[last] != Mod.none || !Letters.modifierMarkFits(v, base: w.base[last]) {
                        reset()
                        return false
                    }
                    // Circumflex and breve share combining class 230 with the tone marks
                    // above, so after one of those they stack the other way and are not
                    // "ấ". The dot below (220) and the horn (216) reorder freely.
                    if v != 0x031B && w.tonePos == last && w.tone != Tone.dot {
                        reset()
                        return false
                    }
                    w.mod[last] = mark.mod
                }
                shown.append(v)
                continue
            }
            guard let info = Letters.decompose(v), w.count < Word.maxLetters else {
                reset()
                return false
            }
            w.append(base: info.base, mod: info.mod, upper: info.upper)
            if info.tone != Tone.none {
                if w.tone != Tone.none {
                    reset()
                    return false
                }
                w.tone = info.tone
                w.tonePos = w.count - 1
            }
            shown.append(v)
        }
        if w.count == 0 { return false }
        word = w
        screen = shown
        raw = shown
        lockedBySpelling = !isValid(word, .prefix)
        seedPending = true
        return true
    }

    /// D20 with D33: the app shows a word before the cursor that `seed(displayed:)`
    /// cannot take, so the next keys go in unchanged until the word ends.
    ///
    /// `shown` is the word's length in the app; ⌫ ends the state once all of it is
    /// deleted. Zero or less leaves the engine empty.
    public mutating func seedOverflow(shown: Int) {
        reset()
        guard shown > 0 else { return }
        overflow = true
        overflowShown =
            shown < VietEngine.overflowShownLimit ? shown : VietEngine.overflowShownLimit
    }

    // MARK: - Letter keys

    var isLocked: Bool { lockedByDouble || lockedBySpelling }
    var modern: Bool { options.tonePlacement == .modern }

    enum Outcome {
        /// The key changed the word in place.
        case applied
        /// The key undid an earlier transform (D26). `appendKey`: add the key as a
        /// letter. `lock`: lock transforms for the rest of the word (not for "ooo").
        case doubled(appendKey: Bool, lock: Bool)
        /// D23: lone Telex `w` appends "ư".
        case appendHornedU
        /// Not a transform here: the key is a plain letter.
        case none
    }

    mutating func handleLetter(_ v: UInt32, _ info: LetterInfo) -> Action {
        if stretch > 0 { return continueStretch(v, info) }
        if let action = beginStretch(v, info) { return action }
        return handleSyllableKey(v, info)
    }

    private mutating func handleSyllableKey(_ v: UInt32, _ info: LetterInfo) -> Action {
        let seeded = seedPending
        seedPending = false
        // Transforms never change a letter's case (D34).
        let isTransformKey =
            options.inputMethod == .vni
            ? (v < 0x80 && isDigit(info.base))
            : (v < 0x80 && !isDigit(info.base))

        if !isLocked && isTransformKey {
            var w = word
            let mode: SpellMode = seeded ? .seeded : .prefix
            switch transform(&w, key: info.base, upper: info.upper, mode: mode) {
            case .applied:
                if isValid(w, mode) {
                    if restoreLength >= VietEngine.rawCapacity { return startOverflow(v) }
                    w.placeTone(modern: modern)
                    word = w
                    appendRestoreKey(v)
                    return commit(typed: v)
                }
            case .doubled(let appendKey, let lock):
                if restoreLength >= VietEngine.rawCapacity { return startOverflow(v) }
                if appendKey {
                    if w.count >= Word.maxLetters { return startOverflow(v) }
                    w.append(base: info.base, mod: Mod.none, upper: info.upper)
                }
                let letters = appendKey ? w.count : VietEngine.firstChange(word, w) + 1
                // Also on a seeded word (D20: "cả" + r → "car").
                if lock {
                    lockedByDouble = true
                    doubleLetters = letters
                }
                word = w
                lockedBySpelling = !isValid(word, .prefix)
                if !isLocked { word.placeTone(modern: modern) }
                var replacedRaw = raw
                replacedRaw.append(v)
                replaced.append(v)
                replaced.push(replacedRaw)
                raw = render(word)
                rawDoubleLetters = letters
                rawDoubleKey = v
                rawDoubleLength = raw.length
                return commit(typed: v)
            case .appendHornedU:
                if w.count >= Word.maxLetters { return startOverflow(v) }
                w.append(base: Ch.u, mod: Mod.hook, upper: info.upper, origin: Origin.loneW)
                if isValid(w, mode) {
                    if restoreLength >= VietEngine.rawCapacity { return startOverflow(v) }
                    w.placeTone(modern: modern)  // "gìw" → "giừ"
                    word = w
                    appendRestoreKey(v)
                    return commit(typed: v)
                }
            case .none:
                break
            }
        }
        return appendLiteral(v, info)
    }

    /// Index of the first letter that differs between two words of the same length.
    static func firstChange(_ a: Word, _ b: Word) -> Int {
        var i = 0
        while i < b.count - 1, a.base[i] == b.base[i], a.mod[i] == b.mod[i] { i += 1 }
        return i
    }

    /// Adds the key as an ordinary letter.
    mutating func appendLiteral(_ v: UInt32, _ info: LetterInfo) -> Action {
        if word.count >= Word.maxLetters || restoreLength >= VietEngine.rawCapacity {
            return startOverflow(v)
        }
        word.append(base: info.base, mod: info.mod, upper: info.upper)
        if info.tone != Tone.none {
            // A precomposed toned letter; a second tone makes the word invalid.
            if word.tone == Tone.none {
                word.tone = info.tone
                word.tonePos = word.count - 1
            } else {
                lockedBySpelling = true
            }
        }
        appendRestoreKey(v)
        if !isLocked {
            word.normalizeHornedUO()
            if !isValid(word, .prefix) { lockedBySpelling = true }
            if !isLocked { word.placeTone(modern: modern) }
        }
        return commit(typed: v)
    }

    /// Applies a Telex or VNI key to `w` if it is a transform there.
    func transform(_ w: inout Word, key: UInt8, upper: Bool, mode: SpellMode) -> Outcome {
        if options.inputMethod == .vni { return vniTransform(&w, key: key, mode: mode) }
        switch key {
        case Ch.s: return toneKey(&w, Tone.acute)
        case Ch.f: return toneKey(&w, Tone.grave)
        case Ch.r: return toneKey(&w, Tone.hook)
        case Ch.x: return toneKey(&w, Tone.tilde)
        case Ch.j: return toneKey(&w, Tone.dot)
        case Ch.z:
            if w.tone == Tone.none { return .none }
            w.tone = Tone.none
            w.tonePos = -1
            return .applied
        case Ch.a, Ch.e, Ch.o: return hatKey(&w, key)
        case Ch.w:
            return hookKey(
                &w, mode: mode, onA: true, onOU: true, loneU: options.inputMethod == .telex)
        case Ch.d: return dKey(&w)
        default: return .none
        }
    }

    /// VNI: 1–5 tones, 0 removes the tone, 6 circumflex, 7 horn, 8 breve, 9 đ.
    /// A digit that does nothing here stays in the word (making it invalid, D30), so the
    /// engine and the screen never disagree (OpenKeyNotes B13).
    func vniTransform(_ w: inout Word, key: UInt8, mode: SpellMode) -> Outcome {
        switch key {
        case UInt8(ascii: "1"): return toneKey(&w, Tone.acute)
        case UInt8(ascii: "2"): return toneKey(&w, Tone.grave)
        case UInt8(ascii: "3"): return toneKey(&w, Tone.hook)
        case UInt8(ascii: "4"): return toneKey(&w, Tone.tilde)
        case UInt8(ascii: "5"): return toneKey(&w, Tone.dot)
        case UInt8(ascii: "0"):
            if w.tone == Tone.none { return .none }
            w.tone = Tone.none
            w.tonePos = -1
            return .applied
        case UInt8(ascii: "6"): return hatAnyKey(&w, mode: mode)
        case UInt8(ascii: "7"): return hookKey(&w, mode: mode, onA: false, onOU: true, loneU: false)
        case UInt8(ascii: "8"): return hookKey(&w, mode: mode, onA: true, onOU: false, loneU: false)
        case UInt8(ascii: "9"): return dKey(&w)
        default: return .none
        }
    }

    /// VNI 6: circumflex on the last a, e or o of the cluster that takes it ("tua6n" →
    /// "tuân"). Again undoes and locks (D26); unlike Telex "ooo", "xoong" has no 6.
    func hatAnyKey(_ w: inout Word, mode: SpellMode) -> Outcome {
        let (s, e) = w.nucleus()
        var i = e - 1
        while i >= s {
            let b = w.base[i]
            if (b == Ch.a || b == Ch.e || b == Ch.o) && w.mod[i] == Mod.hat {
                w.mod[i] = Mod.none
                return .doubled(appendKey: true, lock: true)
            }
            i -= 1
        }
        i = e - 1
        while i >= s {
            let b = w.base[i]
            if b == Ch.a || b == Ch.e || b == Ch.o {
                let saved = w
                VietEngine.putHat(&w, at: i)
                if isValid(w, mode) { return .applied }
                w = saved
            }
            i -= 1
        }
        return .none
    }

    /// Tone key: anywhere after the first vowel with free marking (D28), otherwise only
    /// right after a vowel. The same tone again undoes it (D26).
    func toneKey(_ w: inout Word, _ tone: UInt8) -> Outcome {
        let (s, e) = w.nucleus()
        if s >= e { return .none }
        if !options.freeMarking && !w.isVowel(w.count - 1) { return .none }
        if w.tone == tone {
            w.tone = Tone.none
            w.tonePos = -1
            return .doubled(appendKey: true, lock: true)
        }
        w.tone = tone
        return .applied
    }

    /// aa ee oo: circumflex on the matching vowel of the cluster, even across a final
    /// consonant (D28: "viet" + e → "viêt"). Again undoes it; "ooo" does not lock (D26,
    /// for "xoong").
    func hatKey(_ w: inout Word, _ key: UInt8) -> Outcome {
        let (s, e) = w.nucleus()
        var target = -1
        var i = s
        while i < e {
            if w.base[i] == key { target = i }
            i += 1
        }
        if target < 0 { return .none }
        if w.mod[target] == Mod.hat {
            w.mod[target] = Mod.none
            return .doubled(appendKey: true, lock: key != Ch.o)
        }
        VietEngine.putHat(&w, at: target)
        return .applied
    }

    /// Circumflex on letter `i`, replacing its diacritic (D28 "Phím biến đổi khác
    /// loại"). On the cluster ươ the u loses its horn too ("cươi" + o → "cuôi").
    @inline(__always)
    static func putHat(_ w: inout Word, at i: Int) {
        if w.base[i] == Ch.o && w.mod[i] == Mod.hook && i >= 1 && w.base[i - 1] == Ch.u
            && w.mod[i - 1] == Mod.hook
        {
            // Not "ưo": a lone-w ư must not become a u the user never typed.
            w.mod[i - 1] = Mod.none
            w.origin[i - 1] = Origin.typed
        }
        w.mod[i] = Mod.hat
        w.origin[i] = Origin.typed
    }

    /// Breve/horn key: Telex w (a, o, u), VNI 7 (o, u) and VNI 8 (a). "uo" gets the
    /// horn on both except an open "uơ" (D35: "thuở"). With no target, `loneU` appends
    /// "ư" (D23).
    func hookKey(_ w: inout Word, mode: SpellMode, onA: Bool, onOU: Bool, loneU: Bool) -> Outcome {
        // D23, D31: the i of a bare "gi" belongs to the initial, so a lone w there is ư
        // ("giwax" → "giữa").
        if loneU && w.count == 2 && w.code(0) == Ch.g && w.base[1] == Ch.i && w.mod[1] == Mod.none {
            return .appendHornedU
        }
        let (s, e) = w.nucleus()
        if s < e {
            var i = s
            while onOU && i + 1 < e {
                if w.base[i] == Ch.u && w.base[i + 1] == Ch.o {
                    let uHook = w.mod[i] == Mod.hook
                    let oHook = w.mod[i + 1] == Mod.hook
                    let hasFollower = i + 2 < w.count
                    if oHook && w.origin[i + 1] == Origin.movedHorn {
                        // D35: "uwo" + w has a horn for each ("nguwowif", "nguwoiwf" → "người").
                        let saved = w
                        w.mod[i] = Mod.hook
                        w.origin[i + 1] = Origin.typed
                        if isValid(w, mode) { return .applied }
                        w = saved
                        return .none
                    }
                    if oHook && (uHook || !hasFollower) {
                        w.mod[i] = Mod.none
                        w.mod[i + 1] = Mod.none
                        return .doubled(appendKey: true, lock: true)
                    }
                    let saved = w
                    w.mod[i + 1] = Mod.hook
                    w.origin[i + 1] = Origin.typed
                    if hasFollower { w.mod[i] = Mod.hook }
                    if isValid(w, mode) { return .applied }
                    w = saved
                    return .none
                }
                i += 1
            }
            // Single a/o/u: the last one that leaves a valid prefix ("mua" → "mưa").
            var hooked = -1
            var unhookedTargets = 0
            i = e - 1
            while i >= s {
                let b = w.base[i]
                if (onA && b == Ch.a) || (onOU && (b == Ch.o || b == Ch.u)) {
                    if w.mod[i] == Mod.hook {
                        if hooked < 0 { hooked = i }
                    } else {
                        unhookedTargets += 1
                        let saved = w.mod[i]
                        w.mod[i] = Mod.hook
                        if isValid(w, mode) { return .applied }
                        w.mod[i] = saved
                    }
                }
                i -= 1
            }
            if hooked >= 0 {
                // No other target takes it: undo (D26 "aww" → "aw").
                if w.origin[hooked] != Origin.loneW {
                    w.mod[hooked] = Mod.none
                    return .doubled(appendKey: true, lock: true)
                }
                // D26 "Ngoại lệ": a lone-w "ư" turns back into w ("ww" → "w") only
                // when it is the only target; otherwise the key stays a letter ("waw").
                if unhookedTargets == 0 {
                    w.base[hooked] = Ch.w
                    w.mod[hooked] = Mod.none
                    w.origin[hooked] = Origin.typed
                    return .doubled(appendKey: false, lock: true)
                }
            }
            return .none
        }
        if loneU && !w.hasVowel { return .appendHornedU }
        return .none
    }

    /// Telex d / VNI 9 → đ on the initial d: right after it, or anywhere after a vowel
    /// with free marking (D28: "did" → "đi"), or after the consonant of an abbreviation (D31:
    /// "dcd" → "đc"). Again undoes it.
    func dKey(_ w: inout Word) -> Outcome {
        guard w.count >= 1, w.base[0] == Ch.d else { return .none }
        let eligible =
            w.count == 1
            || (options.freeMarking
                && (w.hasVowel || (w.count == 2 && Spelling.beforeLateD.contains(w.base[1]))))
        guard eligible else { return .none }
        if w.mod[0] == Mod.stroke {
            w.mod[0] = Mod.none
            return .doubled(appendKey: true, lock: true)
        }
        w.mod[0] = Mod.stroke
        return .applied
    }

    // MARK: - Stretched words (D4 "Chữ kéo dài")

    /// Letters that can end a syllable and that no Telex or VNI key is.
    private static let endings: [UInt8] = Array("aceghimnoptuy".utf8)

    /// Whether `v` is the letter `base` as a key gives it, without a mark.
    @inline(__always)
    private static func isKey(_ v: UInt32, _ base: UInt8) -> Bool {
        guard v < 0x80, let info = Letters.decompose(v) else { return false }
        return info.base == base
    }

    /// `v` repeats the key before it, and the keys before the repeated ones make a syllable with a
    /// mark: the word is that syllable, stretched ("choiwf" + "iii" → "chờiiii"). It is found from the
    /// keys, as a repeated a, e or o undoes a mark on the screen ("treex" + "eee"). Nil for any other
    /// word.
    private mutating func beginStretch(_ v: UInt32, _ info: LetterInfo) -> Action? {
        let base = info.base
        let keys = replaced.count > 0 ? replaced.oldest : raw
        guard keys.length > 1, VietEngine.isKey(keys.value(at: keys.length - 1), base),
            options.autoRestore, keys.length < VietEngine.rawCapacity,
            VietEngine.isKey(v, base), VietEngine.endings.contains(base)
        else { return nil }
        var start = keys.length - 1
        while start > 0, VietEngine.isKey(keys.value(at: start - 1), base) { start -= 1 }
        var engine = VietEngine(options: options)
        for i in 0..<start {
            guard let key = Unicode.Scalar(keys.value(at: i)) else { return nil }
            _ = engine.handle(key)
        }
        if !engine.canStretch(base) {
            // The first of the keys ends the syllable: "chowf" + "i".
            guard let key = Unicode.Scalar(keys.value(at: start)) else { return nil }
            _ = engine.handle(key)
            start += 1
            guard engine.canStretch(base) else { return nil }
        }
        let count = keys.length + 1 - start
        // English ends in two of these after such a syllable too ("referee").
        if base == Ch.a || base == Ch.e || base == Ch.o, count < 3 { return nil }
        // It may still become another syllable: "dduu" + "w" is "đưu".
        var plain = self
        _ = plain.handleSyllableKey(v, info)
        guard plain.isLocked || plain.overflow else { return nil }

        var typed = keys
        typed.append(v)
        var shown = engine.screen
        for i in start..<typed.length { shown.append(typed.value(at: i)) }
        let action = VietEngine.diff(from: screen, to: shown, typed: v)
        reset()
        word = engine.word
        screen = shown
        raw = typed
        stretch = count
        lockedBySpelling = true
        return action
    }

    /// The word is a whole syllable with a mark that ends in the letter `base`.
    private func canStretch(_ base: UInt8) -> Bool {
        guard !overflow, stretch == 0, !isLocked, word.count > 0,
            word.base[word.count - 1] == base, VietEngine.carriesMark(screen), keepsMarks
        else { return false }
        // "Wii", "wuuu": a w at the start is as likely a w.
        return word.origin[0] != Origin.loneW || word.tone != Tone.none
    }

    private mutating func continueStretch(_ v: UInt32, _ info: LetterInfo) -> Action {
        let isSame = VietEngine.isKey(v, word.base[word.count - 1])
        if isSame, raw.length < VietEngine.rawCapacity, screen.length < VietEngine.rawCapacity {
            raw.append(v)
            screen.append(v)
            stretch += 1
            return .passThrough
        }
        stretch = 0
        // With no room left for its keys, the word stays as shown.
        if isSame { raw = screen }
        guard !isSame, let typed = withoutStretch(v, info) else { return startOverflow(v) }
        let action = VietEngine.diff(from: screen, to: typed.screen, typed: v)
        self = typed
        return action
    }

    /// Another letter, `v`: not a stretched word after all ("roommate"), nor a syllable. The word as
    /// its keys give it, judged when it ends; nil when it is longer than any syllable (D33).
    private func withoutStretch(_ v: UInt32, _ info: LetterInfo) -> VietEngine? {
        var engine = VietEngine(options: options)
        for i in 0..<raw.length {
            guard let key = Letters.decompose(raw.value(at: i)) else { return nil }
            _ = engine.handleSyllableKey(raw.value(at: i), key)
            if engine.overflow { return nil }
        }
        _ = engine.handleSyllableKey(v, info)
        return engine.overflow ? nil : engine
    }

    /// ⌫ (D32): the text shown becomes the restore baseline.
    private mutating func shortenStretch() {
        stretch -= 1
        var shown = TextBuffer()
        for i in 0..<(screen.length - 1) { shown.append(screen.value(at: i)) }
        if stretch > 0 {
            screen = shown
            raw = shown
        } else {
            seed(displayed: (0..<shown.count).map { shown[$0] })
            seedPending = false
        }
    }

    // MARK: - Word end

    mutating func finishWord(appending key: UInt32?) -> Action {
        if overflow || word.count == 0 {
            reset()
            return .passThrough
        }
        let output = wordEndText
        var action = Action.passThrough
        if output != screen {
            var insert = TextBuffer()
            let common = VietEngine.commonPrefix(screen, output)
            var i = common
            while i < output.length {
                insert.append(output.value(at: i))
                i += 1
            }
            if let key { insert.append(key) }
            action = .replace(deleteCount: screen.length - common, insert: insert)
        }
        reset()
        return action
    }

    /// D4 "Chữ viết tắt bắt đầu bằng dd": the first two keys made the "đ" of a word without a
    /// vowel ("đc", "đhqg"). No English word is written so, and the typist asked for "đ": it is
    /// kept. Not with a vowel: "address" retyped from its first d would become "ađress".
    private var keepsTypedStroke: Bool { !word.hasVowel && startsWithTypedStroke }

    /// The text the word leaves when it ends now: as shown, expanded (D21) or restored (D4).
    var wordEndText: TextBuffer {
        if stretch > 0 { return screen }
        var output = screen
        var expandedWord = false
        if options.advanced == .consonantShortcuts {
            let (expanded, changed) = word.expandedShortcuts(vni: options.inputMethod == .vni)
            if changed {
                expandedWord = true
                var e = expanded
                e.placeTone(modern: modern)
                if Spelling.check(e, .full, allowZFWJ: false) {
                    output = render(e)
                } else if options.autoRestore {
                    output = endOfUnknownWord
                }
            }
        }
        if !expandedWord && options.autoRestore && !keepsTypedStroke {
            if !isStandard {
                output = endOfUnknownWord
            } else if looksEnglish {
                output = restoreText
            }
        }
        return output
    }

    /// What a word that is no syllable of D31 leaves: its marks if they were asked for or it is a
    /// Vietnamese word mistyped, else its keys (D4).
    private var endOfUnknownWord: TextBuffer {
        if isLoose { return withTonePlaced }
        return looksVietnamese() ? screen : restoreText
    }

    /// D20 "Từ D4 vừa khôi phục sau gõ đúp": when ending the word now restores it from a
    /// baseline before the newest double key (D4 "Mốc khôi phục"), the letters up to and
    /// including the one that key left; the input method remembers this engine and, once ⌫
    /// leaves fewer letters, applies keys to it. nil when the word end drops no baseline.
    public var lettersThroughDroppedDouble: Int? {
        guard !overflow, stretch == 0, word.count > 0, rawDoubleLetters > 0 else { return nil }
        let restored = restoreText
        guard restored != raw, restored != screen, wordEndText == restored else { return nil }
        return rawDoubleLetters
    }

    /// Ending the word now leaves it as typed because it is not a valid syllable (D4), whether
    /// or not that changes the text shown.
    public var wordEndRestores: Bool {
        guard options.autoRestore, !overflow, stretch == 0, word.count > 0,
            !isStandard || looksEnglish
        else { return false }
        return wordEndText == restoreText
    }

    /// The double key whose baseline the word end drops (`lettersThroughDroppedDouble`)
    /// and the word as that key left it.
    public var droppedDouble: (key: Unicode.Scalar, shown: [Unicode.Scalar])? {
        guard lettersThroughDroppedDouble != nil, let key = Unicode.Scalar(rawDoubleKey) else {
            return nil
        }
        return (key, (0..<min(rawDoubleLength, raw.length)).map { raw[$0] })
    }

    /// Makes `appText`, the word as the app shows it, the only restore baseline (D4 "Mốc
    /// khôi phục": a word read from the app restores from the text shown then), for a word
    /// the input method takes over from a remembered composition (D20 "Từ D4 vừa khôi phục
    /// sau gõ đúp").
    public mutating func restoreFromAppText(_ appText: [Unicode.Scalar]) {
        raw.removeAll()
        replaced.removeAll()
        rawDoubleLetters = 0
        for scalar in appText.prefix(VietEngine.rawCapacity) { raw.append(scalar.value) }
    }

    /// The replacement that turns `appText`, the word as the app shows it, into the word as
    /// this engine shows it; `.passThrough` when that is `typed` appended. For a word the
    /// app shows differently from the engine (D20 "Từ D4 vừa khôi phục sau gõ đúp").
    public func replacement(of appText: [Unicode.Scalar], typed: Unicode.Scalar) -> Action {
        var old = TextBuffer()
        for scalar in appText.prefix(TextBuffer.capacity) { old.append(scalar.value) }
        return VietEngine.diff(from: old, to: screen, typed: typed.value)
    }

    /// Whether `key` ends the word in `handle` (D4 word boundary), rather than extending it
    /// or resetting.
    public static func endsWord(_ key: Unicode.Scalar) -> Bool {
        let v = key.value
        if (v < 0x20 && v != 0x09 && v != 0x0A && v != 0x0D) || v == 0x7F
            || (v >= 0xF700 && v <= 0xF8FF)
        {
            return false
        }
        return Letters.decompose(v) == nil
    }

    /// D33: restores `restoreText` when auto restore is on and lets the rest of the word
    /// go in unchanged.
    mutating func startOverflow(_ v: UInt32) -> Action {
        overflow = true
        let restored = restoreText
        let restores =
            options.autoRestore && restored != screen && !looksVietnamese(whole: false)
        overflowShown = (restores ? restored.length : screen.length) + 1
        var action = Action.passThrough
        if restores {
            var output = restored
            output.append(v)
            action = VietEngine.diff(from: screen, to: output, typed: nil)
        }
        word = Word()
        screen.removeAll()
        raw.removeAll()
        replaced.removeAll()
        rawDoubleLetters = 0
        return action
    }

    // MARK: - Restore baselines

    /// The text D4 restores (D4 "Mốc khôi phục"). A double key's text that still carries
    /// a mark did not give the letters back, so the baseline before it takes over; the
    /// oldest one in `replaced` is never dropped.
    var restoreText: TextBuffer {
        var text = raw
        var i = replaced.count
        while i > 0 && VietEngine.carriesMark(text) {
            i -= 1
            text = replaced[i]
        }
        return text
    }

    /// Length of the longest restore text, which bounds every key appended to them.
    var restoreLength: Int { replaced.count > 0 ? replaced.oldest.length : raw.length }

    mutating func appendRestoreKey(_ v: UInt32) {
        raw.append(v)
        replaced.append(v)
    }

    /// Restore texts hold ASCII keys, Vietnamese letters and, from a seed, combining
    /// marks, so any non-ASCII scalar is a tone, circumflex, horn, breve or đ.
    static func carriesMark(_ text: TextBuffer) -> Bool {
        var i = 0
        while i < text.length {
            if text.value(at: i) >= 0x80 { return true }
            i += 1
        }
        return false
    }

    // MARK: - Helpers

    func isValid(_ w: Word, _ mode: SpellMode) -> Bool {
        switch options.advanced {
        case .consonantShortcuts:
            // D21: while typing, f/j at the start and g/h/k at the end count as the
            // consonants they stand for.
            return Spelling.check(
                w.expandedShortcuts(vni: options.inputMethod == .vni).word, mode, allowZFWJ: false)
        case .allowZFWJ:
            return Spelling.check(w, mode, allowZFWJ: true)
        case .off:
            return Spelling.check(w, mode, allowZFWJ: false)
        }
    }

    func render(_ w: Word) -> TextBuffer {
        var out = TextBuffer()
        var i = 0
        while i < w.count {
            let tone = i == w.tonePos ? w.tone : Tone.none
            out.append(
                Letters.scalar(base: w.base[i], mod: w.mod[i], tone: tone, upper: w.upper[i] == 1))
            i += 1
        }
        return out
    }

    /// Renders the word, diffs against the screen, and records the new screen.
    mutating func commit(typed v: UInt32) -> Action {
        let rendered = render(word)
        let action = VietEngine.diff(from: screen, to: rendered, typed: v)
        screen = rendered
        return action
    }

    static func commonPrefix(_ a: TextBuffer, _ b: TextBuffer) -> Int {
        let limit = a.length < b.length ? a.length : b.length
        var p = 0
        while p < limit && a.value(at: p) == b.value(at: p) { p += 1 }
        return p
    }

    /// Smallest replacement turning `old` into `new`; `.passThrough` when the only change
    /// is `typed` appended.
    static func diff(from old: TextBuffer, to new: TextBuffer, typed: UInt32?) -> Action {
        let p = commonPrefix(old, new)
        if let typed, p == old.length, new.length == old.length + 1, new.value(at: p) == typed {
            return .passThrough
        }
        var insert = TextBuffer()
        var i = p
        while i < new.length {
            insert.append(new.value(at: i))
            i += 1
        }
        return .replace(deleteCount: old.length - p, insert: insert)
    }
}
