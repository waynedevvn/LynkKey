// Types the Vietnamese word lists in the key orders of D28 and checks each word comes out
// as spelled (D10); types an English list and counts what becomes Vietnamese (D4). Lists:
// docs/internal/research/external-test-inputs/word-lists/, build/word-lists/english-100k.txt.
// A fixed slice runs in every `swift test`; the full sweep writes TSV to build/dict-sweep/:
//   LYNKKEY_DICT=1 swift test -c release --package-path Packages/LynkKeyEngine --filter DictionarySweep
import Foundation
import Testing

@testable import LynkKeyEngine

@Suite("Dictionary sweep")
struct DictionarySweepTests {

    // MARK: - Lists

    static let listDir = ExternalCasesTests.repoRoot
        .appendingPathComponent("docs/internal/research/external-test-inputs/word-lists")
    static let vietnameseLists = ["vi-rs-all-syllables", "gonhanh-vietnamese-22k"]
    static let englishList = ExternalCasesTests.repoRoot.appendingPathComponent(
        "build/word-lists/english-100k.txt")
    static let outDir = ExternalCasesTests.repoRoot.appendingPathComponent("build/dict-sweep")

    /// Lines of a list, trimmed, without duplicates, in file order.
    static func lines(_ url: URL) throws -> [String] {
        var seen = Set<String>()
        return try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces).precomposedStringWithCanonicalMapping }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// A list entry: one or more syllables separated by spaces. `syllables` is nil when an
    /// entry holds anything but Vietnamese letters ("kho?"); those count as not valid
    /// spelling (class C), never silently.
    struct Entry: Sendable {
        var source: String
        var syllables: [SweepSyllable]?
    }

    static func entries(_ list: String) throws -> [Entry] {
        try lines(listDir.appendingPathComponent(list + ".txt")).map(entry)
    }

    static func entry(_ line: String) -> Entry {
        let parts = line.split(separator: " ")
        let parsed = parts.compactMap { SweepSyllable.parse($0) }
        return Entry(source: line, syllables: parsed.count == parts.count ? parsed : nil)
    }

    // MARK: - Configurations

    struct Config: Sendable {
        var name: String
        var options: EngineOptions
    }

    static let vietnameseConfigs = [
        Config(name: "Telex", options: EngineOptions()),
        Config(name: "Telex classic", options: EngineOptions(tonePlacement: .classic)),
        Config(name: "Simple Telex", options: EngineOptions(inputMethod: .simpleTelex)),
        Config(name: "VNI", options: EngineOptions(inputMethod: .vni)),
    ]

    static let englishConfigs =
        vietnameseConfigs + [
            Config(name: "Telex shortcuts", options: EngineOptions(advanced: .consonantShortcuts)),
            Config(
                name: "VNI shortcuts",
                options: EngineOptions(inputMethod: .vni, advanced: .consonantShortcuts)),
            Config(name: "Telex no restore", options: EngineOptions(autoRestore: false)),
        ]

    /// Every word-ending character of D4 besides Space; "⏎" is Return through `endWord`.
    static let punctuationBoundaries: [String] = [
        "⏎", "\t", ",", ".", "!", "?", ";", ":", "(", ")",
        "\"", "'", "-", "/", "…",
    ]

    // MARK: - Typing

    /// Types the syllables separated by Space, then `boundary`; returns the field.
    static func type(
        _ syllables: [SweepSyllable], _ order: KeyOrder, _ config: Config,
        _ letterCase: SweepCase, boundary: String
    ) -> (keys: String, field: [Unicode.Scalar]) {
        var t = Typist(config.options)
        var keys = String.UnicodeScalarView()
        for (i, s) in syllables.enumerated() {
            if i > 0 { keys.append(" ") }
            keys.append(
                contentsOf: SweepKeys.keys(
                    s, order, config.options.inputMethod,
                    config.options.tonePlacement, letterCase))
        }
        keys.append(contentsOf: boundary.unicodeScalars)
        let keyString = String(keys)
        t.type(keyString)
        return (keyString, t.text)
    }

    static func expected(
        _ syllables: [SweepSyllable], _ config: Config, _ letterCase: SweepCase,
        boundary: String
    ) -> [Unicode.Scalar] {
        let words = syllables.map { $0.text(config.options.tonePlacement, letterCase) }
        let end = boundary == "⏎" ? "\n" : boundary
        return Array((words.joined(separator: " ") + end).unicodeScalars)
    }

    struct Failure: Sendable {
        var list: String
        var config: String
        var order: KeyOrder
        var letterCase: SweepCase
        var boundary: String
        var entry: String
        var keys: String
        var output: String
        var expected: String
        /// The first syllable whose output differs.
        var syllable: SweepSyllable
        /// A standard syllable came out wrong, or a non-standard one came out as neither its
        /// keys nor a standard syllable.
        var invariantBroken: Bool

        /// Why the failing syllable is not standard spelling; nil when it is (`SweepSpelling`).
        var violation: String? { SweepSpelling.violation(syllable) }
        var groupKey: String {
            if let v = violation { return "C: \(v)\t-" }
            return "\(syllable.rhyme)\t\(order.rawValue)"
        }
        /// The identity known failures are listed by.
        var id: String { "\(list)\t\(config)\t\(order.rawValue)\t\(letterCase.rawValue)\t\(entry)" }
    }

    /// Keys of syllables the lists hold for completeness ("pẻ", "pên") that D4 "Phím giống tiếng
    /// Việt" gives back as English. "oẻ" is the one people write, and only its older spelling "ỏe".
    static let englishWins: Set<String> = [
        "ore", "pacas", "par", "pary", "pene", "penes", "per", "perm", "pora", "pore", "porm",
        "pose",
    ]

    /// Types `entry` and returns a failure when the field is not the entry as spelled, or
    /// when the entry holds syllables that are not standard spelling and one of them comes
    /// out as neither its keys (D4 restore), the entry with marks D4 keeps, nor a standard syllable (`invariantBroken`).
    static func check(
        _ list: String, _ entry: Entry, _ syllables: [SweepSyllable], _ order: KeyOrder,
        _ config: Config, _ letterCase: SweepCase, boundary: String
    ) -> Failure? {
        let (keys, field) = type(syllables, order, config, letterCase, boundary: boundary)
        let want = expected(syllables, config, letterCase, boundary: boundary)
        let output = String(String.UnicodeScalarView(field))
        let wanted = String(String.UnicodeScalarView(want))
        let end = boundary == "⏎" ? "\n" : boundary
        let outWords =
            output.hasSuffix(end)
            ? output.dropLast(end.count).split(separator: " ", omittingEmptySubsequences: false)
            : []
        let wantWords = wanted.dropLast(end.count).split(
            separator: " ", omittingEmptySubsequences: false)
        let keyWords = keys.dropLast(boundary.count).split(
            separator: " ", omittingEmptySubsequences: false)
        var broken = outWords.count != syllables.count
        let isEnglish = zip(outWords, keyWords).map { out, keys in
            out == keys && englishWins.contains(keys.lowercased())
        }
        var bad = -1
        for (i, s) in syllables.enumerated() where !broken {
            let word = outWords[i]
            if isEnglish[i] { continue }
            if word == wantWords[i] {
                // A non-standard one may keep the marks typed for it (D4 "Chữ đọc được").
                continue
            } else if SweepSpelling.violation(s) != nil {
                if bad < 0 { bad = i }
                // As shown, too (D4 "Phím giống tiếng Việt").
                var before = Typist(config.options)
                before.type(String(keyWords[i]))
                if String(word) == String(keyWords[i]) || String(word) == before.string { continue }
            }
            if bad < 0 { bad = i }
            if SweepSpelling.violation(s) != nil, let out = SweepSyllable.parse(word),
                SweepSpelling.violation(out) == nil, String(word) != wantWords[i]
            {
                continue
            }
            broken = true
        }
        if bad < 0 && !broken { return nil }
        return Failure(
            list: list, config: config.name, order: order, letterCase: letterCase,
            boundary: boundary, entry: entry.source, keys: keys, output: output, expected: wanted,
            syllable: syllables[max(bad, 0)], invariantBroken: broken)
    }

    // MARK: - Converter self-check

    /// Key sequences from the other engine tests, plus "giuwxa" for the tone-after-vowel
    /// order; the converter must produce them.
    static let knownKeys:
        [(word: String, order: KeyOrder, method: EngineOptions.InputMethod, keys: String)] = [
            ("việt", .inlineToneEnd, .telex, "vieetj"),
            ("quyết", .inlineToneEnd, .telex, "quyeets"),
            ("nghiềng", .inlineToneEnd, .telex, "nghieengf"),
            ("chuyện", .inlineToneEnd, .telex, "chuyeenj"),
            ("khuỷu", .inlineToneEnd, .telex, "khuyur"),
            ("khuấy", .inlineToneEnd, .telex, "khuaays"),
            ("xoòng", .inlineToneEnd, .telex, "xooongf"),
            ("trường", .inlineToneEnd, .telex, "truwowngf"),
            ("giữa", .inlineToneAfterVowel, .telex, "giuwxa"),
            ("gì", .inlineToneAfterVowel, .telex, "gif"),
            ("người", .groupToneEnd, .telex, "nguoiwf"),
            ("được", .groupToneEnd, .telex, "dduowcj"),
            ("hoặc", .groupToneEnd, .telex, "hoawcj"),
            ("rượu", .groupToneEnd, .telex, "ruouwj"),
            ("thuở", .groupToneEnd, .telex, "thuowr"),
            ("tương", .wordEndToneEnd, .telex, "tuongw"),
            ("mưa", .wordEndToneEnd, .telex, "muaw"),
            ("tôi", .wordEndToneEnd, .telex, "toio"),
            ("đinh", .wordEndToneEnd, .telex, "dinhd"),
            ("việt", .inlineToneEnd, .vni, "vie6t5"),
            ("việt", .wordEndToneEnd, .vni, "viet65"),
            ("quyết", .inlineToneEnd, .vni, "quye6t1"),
            ("tuần", .inlineToneEnd, .vni, "tua6n2"),
            ("hoặc", .inlineToneEnd, .vni, "hoa8c5"),
            ("thuở", .inlineToneEnd, .vni, "thuo73"),
            ("người", .groupToneEnd, .vni, "nguoi72"),
            ("rượu", .groupToneEnd, .vni, "ruou75"),
            ("được", .groupToneEnd, .vni, "d9uo7c5"),
            ("trường", .wordEndToneEnd, .vni, "truong72"),
            ("đi", .wordEndToneEnd, .vni, "di9"),
        ]

    static func converterMismatches() -> [String] {
        var bad: [String] = []
        for k in knownKeys {
            guard let s = SweepSyllable.parse(k.word) else {
                bad.append("\(k.word): not parsed")
                continue
            }
            let got = String(
                String.UnicodeScalarView(SweepKeys.keys(s, k.order, k.method, .modern)))
            if got != k.keys {
                bad.append("\(k.word) \(k.order.rawValue): \(got), engine tests use \(k.keys)")
            }
        }
        for (word, keys) in [("thuở", "THUOWR"), ("việt", "VIEETJ")] {
            let got = String(
                String.UnicodeScalarView(
                    SweepKeys.keys(
                        SweepSyllable.parse(word)!, .inlineToneEnd, .telex, .modern, .allCaps)))
            if got != keys { bad.append("\(word) ALL CAPS: \(got), expected \(keys)") }
        }
        if SweepSyllable.parse("hòa")!.text(.modern, .lower) != "hoà" {
            bad.append("hòa modern text")
        }
        if SweepSyllable.parse("hoà")!.text(.classic, .capitalized) != "Hòa" {
            bad.append("hoà classic text")
        }
        if SweepSyllable.parse("đường")!.text(.modern, .allCaps) != "ĐƯỜNG" {
            bad.append("đường caps text")
        }
        return bad
    }

    @Test func converterReproducesEngineTestKeys() {
        let bad = Self.converterMismatches()
        #expect(bad.isEmpty, "word-to-keys converter disagrees with engine tests: \(bad)")
    }

    // MARK: - Fixed slice

    static let sliceSeed: UInt64 = 20_261_217
    static let slicePerList = 150

    /// A few hundred entries in every key order, configuration and case: every standard
    /// syllable comes out as spelled, and every other one as its keys or a standard
    /// syllable (`check`).
    @Test func fixedSlice() throws {
        var unexpected: [String] = []
        var typed = 0
        for (listIndex, list) in Self.vietnameseLists.enumerated() {
            let all = try Self.lines(Self.listDir.appendingPathComponent(list + ".txt"))
            #expect(all.count > 1000, "\(list) missing or short")
            var r = SplitMix(seed: Self.sliceSeed, index: UInt64(listIndex))
            for _ in 0..<Self.slicePerList {
                let entry = Self.entry(all[r.below(all.count)])
                guard let syllables = entry.syllables else { continue }
                for config in Self.vietnameseConfigs {
                    for order in KeyOrder.allCases {
                        for letterCase in SweepCase.allCases {
                            typed += 1
                            let boundary = r.chance(80) ? " " : r.pick(Self.punctuationBoundaries)
                            if let f = Self.check(
                                list, entry, syllables, order, config, letterCase,
                                boundary: boundary),
                                f.invariantBroken
                            {
                                unexpected.append(
                                    "\(f.config) \(f.order.rawValue) \(f.letterCase.rawValue): "
                                        + "\(f.keys) gave \(f.output), expected \(f.expected)")
                            }
                        }
                    }
                }
            }
        }
        #expect(typed > 1000)
        #expect(
            unexpected.isEmpty, "\(unexpected.count) dictionary failures: \(unexpected.prefix(20))")
    }

    // MARK: - Full sweep

    static let enabled = ProcessInfo.processInfo.environment["LYNKKEY_DICT"] != nil

    @Test(.enabled(if: enabled))
    func fullSweep() throws {
        let bad = Self.converterMismatches()
        try #require(bad.isEmpty, "word-to-keys converter disagrees with engine tests: \(bad)")
        try FileManager.default.createDirectory(at: Self.outDir, withIntermediateDirectories: true)
        let started = Date()
        var report = "DICTIONARY SWEEP (Vietnamese side)\n"
        var failures: [Failure] = []
        var unparsed = "list\tentry\n"
        var sourceTone = "list\tentry\tmatches modern\tmatches classic\n"
        var standardWrong = 0
        var invariantBroken = 0

        for list in Self.vietnameseLists {
            let all = try Self.entries(list)
            let usable = all.compactMap { e in e.syllables.map { (e, $0) } }
            for e in all where e.syllables == nil { unparsed += "\(list)\t\(e.source)\n" }
            let standard = usable.filter { $0.1.allSatisfy { SweepSpelling.violation($0) == nil } }
            var neither = 0
            for (e, syllables) in usable
            where syllables.contains(where: {
                $0.tone != .none && !$0.sourceToneMatches(.modern)
                    && !$0.sourceToneMatches(.classic)
            }) {
                neither += 1
                sourceTone += "\(list)\t\(e.source)\tno\tno\n"
            }
            report +=
                "\n\(list): \(all.count) entries; \(all.count - usable.count) hold other characters "
                + "(class C, unparsed.tsv); \(usable.count - standard.count) not standard spelling by "
                + "SweepSpelling (class C, typed, failures marked C in the TSV); \(standard.count) standard; "
                + "\(neither) with the tone where neither style puts it (source-tone.tsv)\n"
            report += Self.row([
                "config", "key order", "standard typed", "wrong lower", "wrong Cap", "wrong CAPS",
                "C typed (×3 cases)", "C not as listed", "C invariant broken",
            ])
            for config in Self.vietnameseConfigs {
                for order in KeyOrder.allCases {
                    var wrong: [SweepCase: Int] = [:]
                    var wrongC = 0
                    var brokenC = 0
                    for letterCase in SweepCase.allCases {
                        for (e, syllables) in usable {
                            let f = Self.check(
                                list, e, syllables, order, config, letterCase, boundary: " ")
                            if let f {
                                if f.violation == nil {
                                    wrong[letterCase, default: 0] += 1
                                } else {
                                    if f.output != f.expected { wrongC += 1 }
                                    if f.invariantBroken { brokenC += 1 }
                                }
                                failures.append(f)
                            }
                        }
                    }
                    standardWrong += wrong.values.reduce(0, +)
                    invariantBroken += brokenC
                    report += Self.row([
                        config.name, order.rawValue, "\(standard.count)",
                        "\(wrong[.lower] ?? 0)", "\(wrong[.capitalized] ?? 0)",
                        "\(wrong[.allCaps] ?? 0)",
                        "\(3 * (usable.count - standard.count))", "\(wrongC)", "\(brokenC)",
                    ])
                }
            }
        }

        // Every 20th syllable of the first list with each punctuation boundary of D4.
        let sample = try Self.entries(Self.vietnameseLists[0]).enumerated()
            .filter { $0.offset % 20 == 0 }.compactMap { $0.element.syllables }
        report +=
            "\nPunctuation boundaries (\(sample.count) syllables of \(Self.vietnameseLists[0]), "
            + "inline/tone-end, lower case)\n"
        report += Self.row([
            "config", "boundaries", "standard typed", "wrong", "C typed", "C invariant broken",
        ])
        let sampleC = sample.filter { $0.contains { SweepSpelling.violation($0) != nil } }.count
        for config in Self.vietnameseConfigs {
            var wrong = 0
            var brokenC = 0
            for boundary in Self.punctuationBoundaries {
                for s in sample {
                    if let f = Self.check(
                        "punctuation", Entry(source: s[0].text(.modern, .lower), syllables: s), s,
                        .inlineToneEnd, config, .lower, boundary: boundary)
                    {
                        if f.violation == nil {
                            wrong += 1
                        } else if f.invariantBroken {
                            brokenC += 1
                        }
                        failures.append(f)
                    }
                }
            }
            standardWrong += wrong
            invariantBroken += brokenC
            let n = Self.punctuationBoundaries.count
            report += Self.row([
                config.name, "\(n)", "\((sample.count - sampleC) * n)", "\(wrong)",
                "\(sampleC * n)", "\(brokenC)",
            ])
        }

        report += Self.groupReport(failures)
        try Self.writeFailures(failures)
        try unparsed.write(
            to: Self.outDir.appendingPathComponent("unparsed.tsv"), atomically: true,
            encoding: .utf8)
        try sourceTone.write(
            to: Self.outDir.appendingPathComponent("source-tone.tsv"), atomically: true,
            encoding: .utf8)

        let english = try Self.englishSweep()
        report += english.report
        let edits = try Self.englishEditSweep()
        report += edits.report
        let takenBack = try Self.vietnameseTakenBackSweep()
        report += takenBack.report
        report +=
            "\nelapsed \(Int(Date().timeIntervalSince(started))) s; TSV in build/dict-sweep/\n"
        print(report)
        #expect(standardWrong == 0, "\(standardWrong) standard Vietnamese typings came out wrong")
        #expect(
            invariantBroken == 0,
            "\(invariantBroken) non-standard entries came out as neither keys nor a standard syllable"
        )
        #expect(
            english.invariantBroken == 0,
            "\(english.invariantBroken) English words broke the invariant")
        // D20 "Gõ lại chữ vừa xoá"; the remembered copy is D20's accepted consequence.
        #expect(
            edits.notCopy == 0,
            "\(edits.notCopy) English edit paths came out wrong, besides the remembered copy")
        // A key taken back at once with ⌫ leaves the word as if neither was typed.
        #expect(
            edits.takenBack == 0,
            "\(edits.takenBack) English edit paths changed when the first key was taken back")
        #expect(
            takenBack.broken == 0,
            "\(takenBack.broken) Vietnamese double-key fixes changed when the key was taken back")
    }

    static func row(_ cells: [String]) -> String {
        "| " + cells.joined(separator: " | ") + " |\n"
    }

    /// Failures on standard spelling grouped by the failing syllable's rhyme and the key
    /// order; failures on entries that are not standard spelling (class C) grouped by
    /// the kind of violation. Largest groups first.
    static func groupReport(_ failures: [Failure]) -> String {
        var standard: [String: [Failure]] = [:]
        var notStandard: [String: [Failure]] = [:]
        for f in failures {
            if let v = f.violation {
                let kind =
                    v.hasPrefix("rhyme ")
                    ? "rhyme not in standard spelling"
                    : v.hasPrefix("initial ")
                        ? "initial not in standard spelling"
                        : v.hasPrefix("stop final")
                            ? "stop final with a tone other than sắc, nặng"
                            : v.hasPrefix("qu + ") ? "qu + u, ư, i or open o" : v
                notStandard[kind, default: []].append(f)
            } else {
                standard[f.groupKey, default: []].append(f)
            }
        }
        var out =
            "\nFailures on standard spelling, by rhyme of the failing syllable and key order: "
            + "\(standard.count) groups, \(standard.values.reduce(0) { $0 + $1.count }) failures\n"
        out += row([
            "rhyme", "key order", "failures", "syllables", "configs",
            "example keys → output (expected)",
        ])
        for (key, list) in standard.sorted(by: {
            ($0.value.count, $0.key) > ($1.value.count, $1.key)
        }) {
            let parts = key.split(separator: "\t")
            let configs = Set(list.map(\.config)).sorted().joined(separator: ", ")
            let syllables = Set(list.map { $0.syllable.text(.modern, .lower) })
            let e = list[0]
            out += row([
                String(parts[0]), String(parts[1]), "\(list.count)",
                "\(syllables.count): " + syllables.sorted().prefix(6).joined(separator: " "),
                configs,
                "\(e.config) \(e.letterCase.rawValue): \(e.keys) → \(e.output) (\(e.expected))",
            ])
        }
        out += "\nFailures on entries that are not standard spelling (class C), by violation\n"
        out += row(["violation", "failures", "syllables", "examples"])
        for (kind, list) in notStandard.sorted(by: {
            ($0.value.count, $0.key) > ($1.value.count, $1.key)
        }) {
            let syllables = Set(list.map { $0.syllable.text(.modern, .lower) })
            out += row([
                kind, "\(list.count)", "\(syllables.count)",
                syllables.sorted().prefix(8).joined(separator: " "),
            ])
        }
        return out
    }

    static func writeFailures(_ failures: [Failure]) throws {
        func clean(_ s: String) -> String {
            s.replacingOccurrences(of: "\t", with: "⇥").replacingOccurrences(of: "\n", with: "⏎")
        }
        var tsv =
            "list\tconfig\torder\tcase\tboundary\tentry\tkeys\toutput\texpected\tsyllable\trhyme\tinitial\tclass\n"
        for f in failures {
            tsv +=
                [
                    f.list, f.config, f.order.rawValue, f.letterCase.rawValue, clean(f.boundary),
                    f.entry,
                    clean(f.keys), clean(f.output), clean(f.expected),
                    f.syllable.text(.modern, .lower),
                    f.syllable.rhyme, f.syllable.initial,
                    f.violation.map { "C: " + $0 } ?? "standard",
                ].joined(separator: "\t") + "\n"
        }
        try tsv.write(
            to: outDir.appendingPathComponent("vietnamese-failures.tsv"), atomically: true,
            encoding: .utf8)
    }

    // MARK: - English side

    enum EnglishOutcome: String, CaseIterable {
        case verbatim
        /// Not the keys, and a syllable the engine judges valid (D4: Vietnamese wins).
        case vietnamese
        /// A key typed twice undid a transform and left no mark, so the restore baseline
        /// is the text shown then (D4 "Mốc khôi phục", D26; "coffee" → "cofee").
        case doubleKey
        /// "ddt": the đ of an abbreviation is kept (D4).
        case abbreviation
        /// "torii": a syllable with a mark and its last key again (D4 "Chữ kéo dài").
        case stretched
        /// "haag": it reads as a syllable or its keys look Vietnamese (D4 "Chữ đọc được", "Phím
        /// giống tiếng Việt"). `mostKept` bounds how many.
        case kept
        /// Auto restore off: the word stays as shown (D30, D33).
        case leftAsShown
        case invariantBroken
    }

    /// Types `word` then Space and classifies the word left in the field. "Valid" is the
    /// engine's own spelling check, so a syllable it wrongly accepts is not caught here.
    static func englishOutcome(_ word: String, _ options: EngineOptions) -> (EnglishOutcome, String)
    {
        var t = Typist(options)
        var baselineMoved = false
        var typedSoFar: [Unicode.Scalar] = []
        for k in word.unicodeScalars {
            t.type(String(k))
            typedSoFar.append(k)
            if !t.engine.overflow && Array(t.engine.raw) != typedSoFar { baselineMoved = true }
        }
        let pre = t.engine
        t.type(" ")
        let out = Array(t.text.dropLast())
        let outString = String(String.UnicodeScalarView(out))
        if outString == word { return (.verbatim, outString) }
        if ExternalCasesTests.validSyllable(out[...], allowZFWJ: options.advanced == .allowZFWJ) {
            return (.vietnamese, outString)
        }
        if word.hasPrefix("dd"), outString.hasPrefix("đ"), !word.contains(where: "aeiouy".contains)
        {
            return (.abbreviation, outString)
        }
        let unchangedAtBoundary = pre.overflow || out == pre.shown
        if baselineMoved && (unchangedAtBoundary || out == Array(pre.restoreText)) {
            return (.doubleKey, outString)
        }
        let syllable = out.reversed().drop { $0 == out.last }.reversed() + [out[out.count - 1]]
        if word.dropLast().last == word.last, syllable.count < out.count,
            ExternalCasesTests.validSyllable(
                syllable[...], allowZFWJ: options.advanced == .allowZFWJ)
        {
            return (.stretched, outString)
        }
        if options.autoRestore, unchangedAtBoundary { return (.kept, outString) }
        if !options.autoRestore && unchangedAtBoundary { return (.leftAsShown, outString) }
        return (.invariantBroken, outString)
    }

    /// Of 100,000 English words, those that may keep marks although they are no syllable.
    static let mostKept = 40

    static func englishSweep() throws -> (report: String, invariantBroken: Int) {
        guard FileManager.default.fileExists(atPath: englishList.path) else {
            return (
                "\nENGLISH SIDE SKIPPED: \(englishList.path) is absent; "
                    + "run scripts/research/external-tests/fetch-word-lists.sh\n", 0
            )
        }
        let all = try lines(englishList)
        let words = all.filter {
            $0.unicodeScalars.allSatisfy { $0.value >= 0x61 && $0.value <= 0x7A }
        }
        var report =
            "\nENGLISH SIDE: \(all.count) entries, \(words.count) of only a–z typed then Space, "
            + "\(all.count - words.count) skipped (other characters)\n"
            + "\"became Vietnamese\" uses the engine's own validity check (D31), so it cannot catch a wrongly accepted syllable.\n"
        report += row(["config"] + EnglishOutcome.allCases.map(\.rawValue))
        var tsv = "config\tword\toutcome\toutput\n"
        var broken = 0
        for config in englishConfigs {
            var counts: [EnglishOutcome: Int] = [:]
            for w in words {
                let (outcome, out) = englishOutcome(w, config.options)
                counts[outcome, default: 0] += 1
                if outcome != .verbatim {
                    tsv += "\(config.name)\t\(w)\t\(outcome.rawValue)\t\(out)\n"
                }
            }
            broken += counts[.invariantBroken] ?? 0
            broken += max(0, (counts[.kept] ?? 0) - mostKept)
            report += row([config.name] + EnglishOutcome.allCases.map { "\(counts[$0] ?? 0)" })
        }
        try tsv.write(
            to: outDir.appendingPathComponent("english-changed.tsv"), atomically: true,
            encoding: .utf8)
        return (report, broken)
    }

    /// Telex, through the input method's D20 model (`ImkField`): every word that Space leaves
    /// as typed, then ⌫ k times (k = 2…length: the Space and k − 1 letters) and the deleted
    /// letters again, then Space. Counts outputs that are not the word: a key taken by the
    /// remembered composition (D20 "Từ D4 vừa khôi phục sau gõ đúp"), the kept letters
    /// followed by the retyped ones as their own word (D20 "Chữ cái gõ sát chữ có sẵn"),
    /// another standard syllable, and the rest; and, among them, outputs that carry marks.
    static func englishEditSweep() throws -> (report: String, notCopy: Int, takenBack: Int) {
        guard FileManager.default.fileExists(atPath: englishList.path) else { return ("", 0, 0) }
        let words = try lines(englishList).filter {
            $0.unicodeScalars.allSatisfy { $0.value >= 0x61 && $0.value <= 0x7A }
        }
        let options = EngineOptions()
        func field(_ keys: String) -> ImkField {
            var f = ImkField(options)
            for k in keys.unicodeScalars { f.press(k) }
            return f
        }
        func typed(_ keys: String) -> [Unicode.Scalar] { field(keys).text }
        struct Count {
            var paths = 0, wrong = 0, copy = 0, newWord = 0, syllable = 0, other = 0, marked = 0
        }
        var byK: [Int: Count] = [:]
        var verbatimWords = 0
        var tsv = "word\tk\tkeys\toutput\tclass\tmarked\n"
        var takenBack = 0
        var takenBackTSV = "word\tk\tkeys\toutput\twithout the taken-back key\n"
        for w in words {
            let scalars = Array(w.unicodeScalars)
            guard typed(w + " ") == scalars + [" "] else { continue }
            verbatimWords += 1
            var ending = VietEngine(options: options)
            for key in scalars { _ = ending.handle(key) }
            let restoresAtEnd = ending.wordEndRestores || ending.lastShown == nil
            guard scalars.count >= 1 else { continue }
            for k in 2...max(2, scalars.count) where k <= scalars.count {
                let again = String(String.UnicodeScalarView(scalars.suffix(k - 1)))
                let keys = w + " " + String(repeating: "⌫", count: k) + again + " "
                let edited = field(keys)
                let out = edited.text
                // The first retyped letter taken back at once, then the deleted letters again or
                // another key; each against the same keys without the letter and ⌫.
                let first = String(again.unicodeScalars.first!)
                let deletes = w + " " + String(repeating: "⌫", count: k)
                // D20 "Gõ lại chữ vừa xoá" remembers only a word the word end left as typed.
                for rest in restoresAtEnd
                    ? [
                        again, "a" + again.dropFirst(), "s" + again.dropFirst(),
                        "e" + again.dropFirst(),
                        "A" + again.dropFirst(), "", "⏎",
                    ] : []
                {
                    let backKeys = deletes + first + "⌫" + rest + " "
                    let back = typed(backKeys)
                    let plain = rest == again ? out : typed(deletes + rest + " ")
                    if back != plain {
                        takenBack += 1
                        takenBackTSV +=
                            "\(w)\t\(k)\t\(backKeys)\t\(String(String.UnicodeScalarView(back)))\t"
                            + "\(String(String.UnicodeScalarView(plain)))\n"
                    }
                }
                var c = byK[min(k, 4)] ?? Count()
                c.paths += 1
                if out != scalars + [" "] {
                    c.wrong += 1
                    let word = out.dropLast()
                    let syllable = ExternalCasesTests.validSyllable(word, allowZFWJ: false)
                    let marked = word.contains { $0.value >= 0x80 }
                    let kept = scalars.prefix(scalars.count - (k - 1))
                    let newWord = Array(word) == Array(kept) + typed(again + " ").dropLast()
                    let copy = edited.restoredDoubleKeys > 0
                    let kind = copy ? "copy" : newWord ? "newWord" : syllable ? "syllable" : "other"
                    switch kind {
                    case "copy": c.copy += 1
                    case "newWord": c.newWord += 1
                    case "syllable": c.syllable += 1
                    default: c.other += 1
                    }
                    if marked { c.marked += 1 }
                    tsv +=
                        "\(w)\t\(k)\t\(keys)\t\(String(String.UnicodeScalarView(word)))\t\(kind)\t\(marked)\n"
                }
                byK[min(k, 4)] = c
            }
        }
        try tsv.write(
            to: outDir.appendingPathComponent("english-edit-paths.tsv"), atomically: true,
            encoding: .utf8)
        try takenBackTSV.write(
            to: outDir.appendingPathComponent("english-taken-back.tsv"), atomically: true,
            encoding: .utf8)
        var report =
            "\nENGLISH EDIT PATHS (Telex, IMK model): \(verbatimWords) words that Space leaves as typed; "
            + "word␣, ⌫×k, the k − 1 deleted letters again, ␣\n"
        report += row([
            "k", "paths", "not the word", "remembered copy", "new word", "other syllable", "other",
            "carry marks",
        ])
        for k in byK.keys.sorted() {
            let c = byK[k]!
            report += row([
                k == 4 ? "≥4" : "\(k)", "\(c.paths)", "\(c.wrong)", "\(c.copy)", "\(c.newWord)",
                "\(c.syllable)", "\(c.other)", "\(c.marked)",
            ])
        }
        report +=
            "Same paths, for words the word end left as typed (D4), with the first retyped letter taken "
            + "back at once (letter, ⌫), then the deleted letters, a, s, e, A, Return or nothing more: "
            + "\(takenBack) changed (english-taken-back.tsv)\n"
        return (report, byK.values.reduce(0) { $0 + $1.wrong - $1.copy }, takenBack)
    }

    /// D20 "Từ D4 vừa khôi phục sau gõ đúp" fixes of a mistaken double key ("nhaamff␣⌫⌫f␣"),
    /// against the same keys with that key taken back at once ("nhaamff␣⌫⌫f⌫f␣"): standard
    /// one-syllable entries, lower case, modifiers inline, tone key at the end, Telex and VNI.
    static func vietnameseTakenBackSweep() throws -> (report: String, broken: Int) {
        var report =
            "\nVIETNAMESE DOUBLE-KEY FIX, KEY TAKEN BACK (IMK model): syllable keys, last key again, "
            + "␣⌫⌫, [last key, ⌫,] then the last key, a, Return or nothing, ␣\n"
        report += row(["config", "syllables", "changed"])
        var broken = 0
        var tsv = "config\tkeys\toutput\twithout the taken-back key\n"
        for config in vietnameseConfigs where config.name == "Telex" || config.name == "VNI" {
            var seen = Set<String>()
            var changed = 0
            for list in vietnameseLists {
                for e in try entries(list) {
                    guard let syllables = e.syllables, syllables.count == 1,
                        SweepSpelling.violation(syllables[0]) == nil
                    else { continue }
                    let keys = String(
                        String.UnicodeScalarView(
                            SweepKeys.keys(
                                syllables[0], .inlineToneEnd, config.options.inputMethod,
                                config.options.tonePlacement, .lower)))
                    guard let last = keys.last, seen.insert(keys).inserted else { continue }
                    func typed(_ keys: String) -> [Unicode.Scalar] {
                        var f = ImkField(config.options)
                        for k in keys.unicodeScalars { f.press(k) }
                        return f.text
                    }
                    // A word kept as shown is mended there, not from its keys (D4 "Phím giống
                    // tiếng Việt").
                    let slip = keys + String(last) + " "
                    guard typed(slip) == Array(slip.unicodeScalars) else { continue }
                    let deletes = slip + "⌫⌫"
                    for next in [String(last), "a", "", "⏎"] {
                        let backKeys = deletes + String(last) + "⌫" + next + " "
                        let back = typed(backKeys)
                        let plain = typed(deletes + next + " ")
                        if back != plain {
                            changed += 1
                            tsv +=
                                "\(config.name)\t\(backKeys)\t\(String(String.UnicodeScalarView(back)))\t"
                                + "\(String(String.UnicodeScalarView(plain)))\n"
                        }
                    }
                }
            }
            report += row([config.name, "\(seen.count)", "\(changed)"])
            broken += changed
        }
        try tsv.write(
            to: outDir.appendingPathComponent("vietnamese-taken-back.tsv"), atomically: true,
            encoding: .utf8)
        return (report, broken)
    }
}
