import Foundation
import Testing

@testable import LynkKeyEngine

// Research harness: compares four Backspace policies on every syllable the engine
// accepts (criteria and results: docs/internal/research/BackspacePolicy.md). Not part
// of the regular suite; run with LYNKKEY_PROOF=1.
//
// - lynkkey:      D32, the real engine: ⌫ deletes the last character shown with every mark
//             on it, and the app deletes it ("hoà" ⌫ → "ho").
// - keepTone: the tone stays with the word while it has a vowel and is re-placed for
//             the rest ("hoà" ⌫ → "hò"), modelled on top of the real engine.
// - undo:     ⌫ undoes the last key, except that a key whose mark landed on the last
//             character deletes that character (a model fitted to measured iOS results).
// - toneFirst: ⌫ removes the tone when the word has one, otherwise the last character.

private enum Policy: String, CaseIterable { case lynkkey, keepTone, undo, toneFirst }

private struct Field {
    var e: VietEngine
    var text: [Unicode.Scalar] = []
    var history: [(VietEngine, [Unicode.Scalar])] = []

    init(_ options: EngineOptions) { e = VietEngine(options: options) }

    mutating func apply(_ action: Action, key: Unicode.Scalar?) {
        switch action {
        case .passThrough:
            if let key { text.append(key) }
        case .replace(let deleteCount, let insert):
            text.removeLast(deleteCount)
            text.append(contentsOf: insert)
        }
    }

    mutating func press(_ key: Unicode.Scalar) {
        history.append((e, text))
        apply(e.handle(key), key: key)
    }

    mutating func seed(_ shown: String) {
        text = Array(shown.unicodeScalars)
        e.seed(displayed: shown.unicodeScalars)
        history = []
    }

    /// A word already in the app. ⌫ never reads it back (D20 reads on letter and mark
    /// keys only), so the app deletes the last character itself.
    mutating func committed(_ shown: String) {
        e = VietEngine(options: e.options)
        text = Array(shown.unicodeScalars)
        history = []
    }

    /// A letter or mark key as the input method sends it: with no word in progress,
    /// D20 first reads the word before the caret.
    mutating func pressReadingBack(_ key: Unicode.Scalar) {
        if !e.isComposing, !text.isEmpty { seed(string) }
        press(key)
    }

    mutating func lynkKeyBackspace() {
        if !text.isEmpty { text.removeLast() }
        e.backspace()
    }

    /// The word is the initial "qu" alone: its u is not a rhyme, so it keeps no tone.
    static func isBareQu(_ w: Word) -> Bool {
        w.count == 2 && w.code(0) == Ch.q && w.base[1] == Ch.u && w.mod[1] == Mod.none
    }

    /// The tone survives ⌫ while a vowel is left and is placed again on the rest of the
    /// word.
    mutating func keepToneBackspace() {
        let tone = e.word.tone
        let tracking = e.isComposing && !e.overflow
        lynkKeyBackspace()
        guard tracking, tone != Tone.none, e.word.count > 0, e.word.hasVowel,
            !Field.isBareQu(e.word)
        else { return }
        let shownCount = e.screen.count
        e.word.tone = tone
        e.lockedBySpelling = !e.isValid(e.word, .prefix)
        if !e.isLocked || e.word.tonePos < 0 { e.word.placeTone(modern: e.modern) }
        let rendered = e.render(e.word)
        text.removeLast(shownCount)
        text.append(contentsOf: rendered)
        e.screen = rendered
        e.raw = rendered
    }

    mutating func backspace(_ policy: Policy) {
        switch policy {
        case .lynkkey:
            lynkKeyBackspace()
            history = []
        case .keepTone:
            keepToneBackspace()
            history = []
        case .toneFirst:
            if e.isComposing, !e.overflow, e.word.tone != Tone.none {
                let shownCount = e.screen.count
                e.word.tone = Tone.none
                e.word.tonePos = -1
                e.lockedBySpelling = !e.isValid(e.word, .prefix)
                let rendered = e.render(e.word)
                text.removeLast(shownCount)
                text.append(contentsOf: rendered)
                e.screen = rendered
                e.raw = rendered
            } else {
                lynkKeyBackspace()
            }
            history = []
        case .undo:
            guard let (previous, previousText) = history.last else {
                lynkKeyBackspace()
                return
            }
            let lastCharacterChanged =
                previousText.count == text.count && previousText.last != text.last
            if lastCharacterChanged {
                lynkKeyBackspace()
                history = []
            } else {
                e = previous
                text = previousText
                history.removeLast()
            }
        }
    }

    mutating func type(_ keys: String, _ policy: Policy) {
        for k in keys.unicodeScalars {
            if k == "⌫" { backspace(policy) } else { press(k) }
        }
    }

    var string: String { String(String.UnicodeScalarView(text)) }

    /// Everything that decides what later keys do, for BFS deduplication.
    var stateKey: String {
        var s =
            string + "|\(e.lockedByDouble)\(e.doubleLetters)\(e.lockedBySpelling)\(e.seedPending)"
        for (_, t) in history { s += "|" + String(String.UnicodeScalarView(t)) }
        return s
    }
}

private func options(_ placement: EngineOptions.TonePlacement = .modern) -> EngineOptions {
    var o = EngineOptions()
    o.tonePlacement = placement
    return o
}

private func run(
    _ keys: String, _ policy: Policy, _ placement: EngineOptions.TonePlacement = .modern
) -> String {
    var f = Field(options(placement))
    f.type(keys, policy)
    return f.string
}

private let toneKeys: [Unicode.Scalar] = ["s", "f", "r", "x", "j"]

/// A syllable the engine accepts, with the shortest Telex keys found for it.
private struct Syllable {
    let keys: String
    let shown: String
    let tone: UInt8
}

/// Breadth-first over letter keys, so the first keys found for a display are the
/// shortest. Keeps toneless prefixes the spelling check accepts, then adds each tone.
private func syllables() -> [Syllable] {
    let letters = Array("abcdeghiklmnopqrstuvwxy".unicodeScalars)
    var seen = Set<String>()
    var out: [Syllable] = []
    var frontier: [(String, VietEngine)] = [("", VietEngine(options: options()))]
    for _ in 0..<9 {
        var next: [(String, VietEngine)] = []
        for (keys, e) in frontier {
            for k in letters {
                var e2 = e
                _ = e2.handle(k)
                guard e2.word.tone == Tone.none, !e2.lockedBySpelling, !e2.lockedByDouble,
                    !e2.overflow
                else { continue }
                let shown = String(String.UnicodeScalarView(e2.shown))
                guard seen.insert(shown).inserted else { continue }
                let k2 = keys + String(k)
                next.append((k2, e2))
                if e2.isValid(e2.word, .full) {
                    out.append(Syllable(keys: k2, shown: shown, tone: Tone.none))
                    for t in toneKeys {
                        var e3 = e2
                        _ = e3.handle(t)
                        let s3 = String(String.UnicodeScalarView(e3.shown))
                        if e3.word.tone != Tone.none, e3.isValid(e3.word, .full),
                            seen.insert(s3).inserted
                        {
                            out.append(
                                Syllable(keys: k2 + String(t), shown: s3, tone: e3.word.tone))
                        }
                    }
                }
            }
        }
        frontier = next
    }
    return out
}

/// Fewest keys from `start` to `target`, over `alphabet`, at most `limit` keys.
private func shortest(
    from start: Field, to target: String, alphabet: [Unicode.Scalar], policy: Policy, limit: Int
) -> Int? {
    if start.string == target { return 0 }
    var seen: Set<String> = [start.stateKey]
    var frontier = [start]
    for depth in 1...limit {
        var next: [Field] = []
        for f in frontier {
            for k in alphabet {
                var g = f
                if k == "⌫" { g.backspace(policy) } else { g.press(k) }
                if g.string == target { return depth }
                if g.text.count > target.unicodeScalars.count + 2 { continue }
                if seen.insert(g.stateKey).inserted { next.append(g) }
            }
        }
        frontier = next
    }
    return nil
}

private func stripTone(_ s: String) -> String {
    let marks: Set<UInt32> = [0x0300, 0x0301, 0x0303, 0x0309, 0x0323]
    let d = s.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
        !marks.contains($0.value)
    }
    return String(String.UnicodeScalarView(d)).precomposedStringWithCanonicalMapping
}

private func toneOf(_ s: String) -> UInt32? {
    let marks: Set<UInt32> = [0x0300, 0x0301, 0x0303, 0x0309, 0x0323]
    return s.decomposedStringWithCanonicalMapping.unicodeScalars.first { marks.contains($0.value) }?
        .value
}

@Suite(.serialized)
struct BackspacePolicyProofTests {
    static let enabled = ProcessInfo.processInfo.environment["LYNKKEY_PROOF"] != nil

    @Test(.enabled(if: enabled))
    func modelsReproduceMeasuredResults() {
        // undo: iOS 26.5 Telex; keepTone: CompetitorComparison.md sections 4.1 and 4.2;
        // lynkkey: TypingCorrectionHabits.md section 1.1 and the examples of D32.
        let cases: [(String, [Policy: String])] = [
            ("cass⌫", [.undo: "cá", .keepTone: "ca", .lynkkey: "ca"]),
            ("carr⌫r", [.undo: "car", .keepTone: "cả", .lynkkey: "cả"]),
            ("hoaf⌫", [.undo: "ho", .keepTone: "hò", .lynkkey: "ho"]),
            ("tieengs⌫", [.undo: "tiêng", .keepTone: "tiến", .lynkkey: "tiến"]),
            ("tieengs⌫⌫", [.undo: "tiên", .keepTone: "tiế", .lynkkey: "tiế"]),
            ("nguowif⌫", [.undo: "ngươi", .keepTone: "ngườ", .lynkkey: "ngườ"]),
            ("vieetj⌫", [.undo: "viêt", .keepTone: "việ", .lynkkey: "việ"]),
            ("vieetj⌫⌫", [.keepTone: "vị", .lynkkey: "vi"]),
            ("toans⌫", [.undo: "toan", .keepTone: "toá", .lynkkey: "toá"]),
            ("cas⌫", [.undo: "c", .keepTone: "c", .lynkkey: "c"]),
            ("quas⌫", [.keepTone: "qu", .lynkkey: "qu"]),
            ("tosan⌫", [.undo: "toá", .keepTone: "toá"]),
            ("ngoans⌫", [.undo: "ngoan", .keepTone: "ngoá"]),
            ("cass⌫s", [.undo: "cas", .keepTone: "cá", .lynkkey: "cá"]),
            ("bans⌫f", [.undo: "bàn", .keepTone: "bà"]),
            ("hoaf⌫e", [.undo: "hoe", .keepTone: "hoè", .lynkkey: "hoe"]),
            // Examples quoted in BackspacePolicy.md.
            ("hoas⌫a", [.keepTone: "hoá", .lynkkey: "hoa"]),
            ("ngoans⌫⌫an", [.keepTone: "ngoán", .lynkkey: "ngoan"]),
            ("hoaf⌫ef", [.lynkkey: "hoè"]),
            ("oes⌫as", [.keepTone: "oas", .lynkkey: "oá"]),
        ]
        var failures: [String] = []
        for (keys, expected) in cases {
            for (policy, want) in expected {
                let got = run(keys, policy)
                if got != want { failures.append("\(policy) \(keys): \(got) ≠ \(want)") }
            }
        }
        if run("hoaf⌫", .lynkkey, .classic) != "hò" { failures.append("lynkkey classic hoaf⌫") }
        if run("hoafn⌫", .lynkkey, .classic) != "hoà" { failures.append("lynkkey classic hoafn⌫") }
        if run("hoafn⌫", .keepTone, .classic) != "hòa" {
            failures.append("keepTone classic hoafn⌫")
        }
        print("MODEL CHECK: \(failures.isEmpty ? "all match" : failures.joined(separator: "; "))")
        #expect(failures.isEmpty)
    }

    @Test(.enabled(if: enabled))
    func properties() {
        let all = syllables()
        let toned = all.filter { $0.tone != Tone.none }
        print("SYLLABLES: \(all.count) shown forms, \(toned.count) with a tone")

        // A. Is the result of ⌫ a function of what the screen shows?
        // Histories for one toned display: the tone key at every position after the
        // first vowel key (D28), and the same word already in the app, where ⌫ goes to
        // the app.
        for policy in Policy.allCases {
            var displays = 0
            var ambiguous = 0
            var continuationDiffers = 0
            var example = ""
            var continuationExample = ""
            for s in toned {
                let base = Array(s.keys.unicodeScalars.dropLast())
                let t = s.keys.unicodeScalars.last!
                guard
                    let firstVowel = base.firstIndex(where: { "aeiouy".unicodeScalars.contains($0) }
                    )
                else { continue }
                var histories: [Field] = []
                for i in (firstVowel + 1)...base.count {
                    var keys = base
                    keys.insert(t, at: i)
                    var f = Field(options())
                    f.type(String(String.UnicodeScalarView(keys)), policy)
                    if f.string == s.shown { histories.append(f) }
                }
                var inApp = Field(options())
                inApp.committed(s.shown)
                histories.append(inApp)
                guard histories.count > 1 else { continue }
                displays += 1
                var results = Set<String>()
                var afterStates: [Field] = []
                for var f in histories {
                    f.backspace(policy)
                    results.insert(f.string)
                    afterStates.append(f)
                }
                if results.count > 1 {
                    ambiguous += 1
                    if example.isEmpty {
                        example = "\(s.shown) ⌫ → \(results.sorted().joined(separator: " / "))"
                    }
                } else {
                    var differs = false
                    for k in "asfrxjzeowdn".unicodeScalars {
                        var outs = Set<String>()
                        for var f in afterStates {
                            f.pressReadingBack(k)
                            outs.insert(f.string)
                        }
                        if outs.count > 1 {
                            differs = true
                            if continuationExample.isEmpty {
                                continuationExample =
                                    "\(s.shown) ⌫ then \(k) → \(outs.sorted().joined(separator: " / "))"
                            }
                        }
                    }
                    if differs { continuationDiffers += 1 }
                }
            }
            print(
                "A \(policy): \(displays) displays with ≥2 histories; ⌫ result differs by history: \(ambiguous); same result but next key differs: \(continuationDiffers). \(example) \(continuationExample)"
            )
        }

        // B. Does the result of ⌫ depend on the tone-placement style (D15)?
        // C. When does ⌫ drop the tone although a vowel is left to carry it?
        for policy in Policy.allCases {
            var styleDiffers = 0
            var droppedWithVowelLeft = 0
            var events = 0
            var example = ""
            for s in toned {
                var modern = Field(options(.modern))
                modern.type(s.keys, policy)
                var classic = Field(options(.classic))
                classic.type(s.keys, policy)
                modern.backspace(policy)
                classic.backspace(policy)
                let m = modern.string
                let c = classic.string
                events += 1
                if (toneOf(m) != nil) != (toneOf(c) != nil) || stripTone(m) != stripTone(c) {
                    styleDiffers += 1
                    if example.isEmpty { example = "\(s.keys)⌫: modern \(m), classic \(c)" }
                }
                let vowelLeft =
                    stripTone(m).unicodeScalars.contains {
                        "aeiouyăâêôơư".unicodeScalars.contains($0)
                    } && !(stripTone(m) == "qu")
                if vowelLeft && toneOf(m) == nil { droppedWithVowelLeft += 1 }
            }
            print(
                "B/C \(policy): \(events) toned syllables ⌫ once. Kept-or-dropped tone differs between modern and classic: \(styleDiffers). Tone dropped while a vowel is left (modern): \(droppedWithVowelLeft). \(example)"
            )
        }

        // B2. Does ⌫ in the word being typed give what the app's own ⌫ gives on the same
        // word once typing has moved on (the last character, with its marks)?
        for placement in [EngineOptions.TonePlacement.modern, .classic] {
            var line = "B2 \(placement):"
            for policy in Policy.allCases {
                var differs = 0
                var example = ""
                for s in toned {
                    var f = Field(options(placement))
                    f.type(s.keys, policy)
                    let native = String(String.UnicodeScalarView(f.text.dropLast()))
                    f.backspace(policy)
                    if f.string != native {
                        differs += 1
                        if example.isEmpty { example = " (\(s.keys)⌫: \(f.string), app \(native))" }
                    }
                }
                line += " \(policy) \(differs)\(example);"
            }
            print(line + " of \(toned.count) toned syllables")
        }

        // D. How many ⌫ erase a whole toned word (the "delete and retype" habit)?
        for policy in Policy.allCases {
            var presses = 0
            var chars = 0
            var replaced = 0
            for s in toned {
                var f = Field(options())
                f.type(s.keys, policy)
                chars += f.text.count
                var n = 0
                while !f.text.isEmpty && n < 20 {
                    let before = f.text
                    f.backspace(policy)
                    n += 1
                    if f.text != Array(before.dropLast()) { replaced += 1 }
                }
                presses += n
            }
            print(
                "D \(policy): ⌫ to erase \(toned.count) toned words: \(presses) presses for \(chars) characters; \(replaced) presses change more than the last character (Lynk Key must replace text, N3)"
            )
        }

        // E. Share of syllables with a tone in everyday text: the 60 all-Vietnamese
        // sentences that open SimCorpus.
        var syllableCount = 0
        var tonedCount = 0
        for sentence in SimCorpus.sentences.prefix(60) {
            for word in sentence.split(whereSeparator: { !$0.isLetter }) {
                syllableCount += 1
                if toneOf(String(word)) != nil { tonedCount += 1 }
            }
        }
        print("E corpus: \(tonedCount) of \(syllableCount) words carry a tone")
    }

    @Test(.enabled(if: enabled))
    func recoveryCost() {
        let all = syllables()
        let byShown = Dictionary(all.map { ($0.shown, $0) }, uniquingKeysWith: { a, _ in a })

        struct Case {
            let intent: String
            let typed: String
            let target: Syllable
            let toneOnLast: Bool
            let habit: String
        }
        var cases: [Case] = []
        for s in all {
            let base = s.keys
            if s.tone == Tone.none {
                // I1: a stray tone key after a toneless word ("ngoan" + s).
                for t in toneKeys {
                    let typed = base + String(t)
                    let shown = run(typed, .lynkkey)
                    guard toneOf(shown) != nil else { continue }
                    let last = shown.unicodeScalars.last.map { String($0) } ?? ""
                    cases.append(
                        Case(
                            intent: "I1 stray tone", typed: typed, target: s,
                            toneOnLast: toneOf(last) != nil, habit: "⌫"))
                }
            } else {
                let bare = String(String.UnicodeScalarView(s.keys.unicodeScalars.dropLast()))
                let shown = s.shown
                let last = shown.unicodeScalars.last.map { String($0) } ?? ""
                let onLast = toneOf(last) != nil
                // I2: the wrong tone key ("toans" meant "toanf").
                for t in toneKeys where String(t) != String(s.keys.unicodeScalars.last!) {
                    let typed = bare + String(t)
                    let shownWrong = run(typed, .lynkkey)
                    guard toneOf(shownWrong) != nil, shownWrong != shown else { continue }
                    let lastWrong = shownWrong.unicodeScalars.last.map { String($0) } ?? ""
                    cases.append(
                        Case(
                            intent: "I2 wrong tone", typed: typed, target: s,
                            toneOnLast: toneOf(lastWrong) != nil,
                            habit: "⌫" + String(s.keys.unicodeScalars.last!)))
                }
                // I4: the tone key doubled ("cass" meant "cas").
                cases.append(
                    Case(
                        intent: "I4 doubled tone",
                        typed: s.keys + String(s.keys.unicodeScalars.last!), target: s,
                        toneOnLast: onLast, habit: "⌫"))
                // I3: a wrong last letter, then the tone ("hoaf" meant "hoef").
                let bareKeys = Array(bare.unicodeScalars)
                if let lastKey = bareKeys.last, "aeiouy".unicodeScalars.contains(lastKey) {
                    for v in "aeiouy".unicodeScalars where v != lastKey {
                        var wrong = bareKeys
                        wrong[wrong.count - 1] = v
                        let typed =
                            String(String.UnicodeScalarView(wrong))
                            + String(s.keys.unicodeScalars.last!)
                        let shownWrong = run(typed, .lynkkey)
                        guard let w = byShown[shownWrong], w.tone != Tone.none, shownWrong != shown
                        else { continue }
                        let lastWrong = shownWrong.unicodeScalars.last.map { String($0) } ?? ""
                        cases.append(
                            Case(
                                intent: "I3 wrong last vowel", typed: typed, target: s,
                                toneOnLast: toneOf(lastWrong) != nil,
                                habit: "⌫⌫" + String(lastKey) + String(s.keys.unicodeScalars.last!))
                        )
                    }
                }
            }
        }
        print("CASES: \(cases.count)")

        let telexLetters: (String) -> String = { word in
            var out = ""
            for ch in stripTone(word) {
                switch ch {
                case "â": out += "aa"
                case "ă": out += "aw"
                case "ê": out += "ee"
                case "ô": out += "oo"
                case "ơ": out += "ow"
                case "ư": out += "uw"
                case "đ": out += "dd"
                default: out.append(ch)
                }
            }
            return out
        }
        let toneKeyFor: (String) -> String = { w in
            switch toneOf(w) {
            case 0x0301: "s"
            case 0x0300: "f"
            case 0x0309: "r"
            case 0x0303: "x"
            case 0x0323: "j"
            default: "z"
            }
        }
        // The keys of a typist used to deleting the last character with its marks: ⌫ back
        // to the first wrong character, retype the rest, then the tone key if the tone
        // shown is still wrong.
        let retypeHabit: (String, String) -> String = { typed, target in
            let shown = Array(run(typed, .lynkkey).unicodeScalars)
            let want = Array(target.unicodeScalars)
            var p = 0
            while p < shown.count, p < want.count, shown[p] == want[p] { p += 1 }
            var keys = String(repeating: "⌫", count: shown.count - p)
            keys += telexLetters(String(String.UnicodeScalarView(want[p...])))
            let got = run(typed + keys, .lynkkey)
            if got != target, stripTone(got) == stripTone(target) { keys += toneKeyFor(target) }
            return keys
        }

        let keysForTarget: (Syllable) -> [Unicode.Scalar] = { s in
            var set = Set(s.keys.unicodeScalars)
            set.subtract(toneKeys)
            return Array(set).sorted { $0.value < $1.value }
        }

        struct Tally {
            var n = 0
            var fixedByBackspace = 0
            var costAfterBackspace = 0
            var unreachedAfterBackspace = 0
            var costNoZ = 0
            var unreachedNoZ = 0
            var best = 0
            var bestUnreached = 0
            var habitWorks = 0
            var retypeWorks = 0
            var retypeKeys = 0
        }
        var unreachedExamples = Set<String>()
        var retypeFailures: [String: [String]] = [:]
        var table: [String: Tally] = [:]
        for c in cases {
            let alphabetZ: [Unicode.Scalar] = ["⌫"] + toneKeys + ["z"] + keysForTarget(c.target)
            let alphabetNoZ: [Unicode.Scalar] = ["⌫"] + toneKeys + keysForTarget(c.target)
            let retype = retypeHabit(c.typed, c.target.shown)
            for policy in Policy.allCases {
                var f = Field(options())
                f.type(c.typed, policy)
                let bestAny = shortest(
                    from: f, to: c.target.shown, alphabet: alphabetZ, policy: policy, limit: 6)
                var g = f
                g.backspace(policy)
                let afterZ = shortest(
                    from: g, to: c.target.shown, alphabet: alphabetZ, policy: policy, limit: 6)
                let afterNoZ = shortest(
                    from: g, to: c.target.shown, alphabet: alphabetNoZ, policy: policy, limit: 6)
                for key in [
                    "\(c.intent) | all | \(policy)",
                    "\(c.intent) | tone on last char: \(c.toneOnLast) | \(policy)",
                ] {
                    var t = table[key] ?? Tally()
                    t.n += 1
                    if let b = bestAny { t.best += b } else { t.bestUnreached += 1 }
                    if g.string == c.target.shown { t.fixedByBackspace += 1 }
                    if run(c.typed + c.habit, policy) == c.target.shown { t.habitWorks += 1 }
                    t.retypeKeys += retype.unicodeScalars.count
                    let retyped = run(c.typed + retype, policy)
                    if retyped == c.target.shown {
                        t.retypeWorks += 1
                    } else if key.contains("| all |"),
                        retypeFailures["\(c.intent) \(policy)", default: []].count < 4
                    {
                        retypeFailures["\(c.intent) \(policy)", default: []].append(
                            "\(c.typed)+\(retype) → \(retyped), want \(c.target.shown)")
                    }
                    if let a = afterZ {
                        t.costAfterBackspace += 1 + a
                    } else {
                        t.unreachedAfterBackspace += 1
                        unreachedExamples.insert("\(c.typed) → \(g.string) (\(policy))")
                    }
                    if let a = afterNoZ { t.costNoZ += 1 + a } else { t.unreachedNoZ += 1 }
                    table[key] = t
                }
            }
        }
        print(
            "intent | subset | policy | n | ⌫ alone fixes | mean keys if first key is ⌫ (z allowed) | unreached | mean keys, no z | unreached no z | mean best keys, any first key | unreached | undo-habit keys reach target | retype-habit keys reach target | mean retype-habit keys"
        )
        for key in table.keys.sorted() {
            let t = table[key]!
            let reached = t.n - t.unreachedAfterBackspace
            let reachedNoZ = t.n - t.unreachedNoZ
            func f(_ x: Int, _ d: Int) -> String {
                d == 0 ? "–" : String(format: "%.2f", Double(x) / Double(d))
            }
            print(
                "\(key) | \(t.n) | \(t.fixedByBackspace) | \(f(t.costAfterBackspace, reached)) | \(t.unreachedAfterBackspace) | \(f(t.costNoZ, reachedNoZ)) | \(t.unreachedNoZ) | \(f(t.best, t.n - t.bestUnreached)) | \(t.bestUnreached) | \(t.habitWorks) | \(t.retypeWorks) | \(f(t.retypeKeys, t.n))"
            )
        }
        for key in retypeFailures.keys.sorted() {
            print("RETYPE FAILS \(key): \(retypeFailures[key]!.joined(separator: "; "))")
        }
        print("UNREACHED after ⌫: \(unreachedExamples.sorted().joined(separator: "; "))")
    }
}
