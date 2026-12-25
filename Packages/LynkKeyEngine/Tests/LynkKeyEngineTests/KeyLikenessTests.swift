import Foundation
import LynkKeyEngine
import Testing

@Suite("A mistyped Vietnamese word is no worse after Space, and English comes back (D4)")
struct KeyLikenessTests {
    static let vni = EngineOptions(inputMethod: .vni)

    @Test(
        "a slip of the hand keeps the marks shown",
        arguments: [
            Case("lieetjk ", "liệtk "), Case("luowgn ", "lươgn "), Case("ddungsg ", "đúngg "),
            Case("huwnge ", "hưnge "), Case("nhaamff ", "nhâmf "), Case("caasj ", "cậ "),
            Case("ddna ", "đna "), Case("ddcus ", "đcus "), Case("nghieenfgh ", "nghiềngh "),
            Case("Lieetjk, ", "Liệtk, "), Case("LIEETJK ", "LIỆTK "),
        ])
    func slips(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test("⌫ then mends the word as shown")
    func mended() {
        expectTyped("lieetjk⌫ ", "liệt ")
        expectTyped("ddungsg ⌫⌫ ", "đúng ")
    }

    @Test(
        "keys that are likelier English, in a word that is a syllable or not",
        arguments: [
            "was ", "war ", "wrong ", "won ", "worst ", "here ", "per ", "away ", "refer ",
            "parts ",
            "pairs ", "meters ", "motors ", "verse ", "refuse ", "reset ", "pasta ", "Paris ",
            "daisy ", "hungry ", "thief ", "tuesdays ", "cheesy ", "beeswax ", "Thursday ",
            "ddress ", "ifndef ", "pwd ", "wget ", "setx ", "execve ", "nginx ", "regex ", "unix ",
        ])
    func english(_ keys: String) {
        expectTyped(keys, keys)
        expectTyped(keys.uppercased(), keys.uppercased())
    }

    @Test(
        "two syllables without marks, as in a file name, lose no letter",
        arguments: [
            "danhsach ", "hocsinh ", "chinhsua ", "cuocsong ", "anhxinh ", "nhanxet ", "tamsu ",
            "ngocson ", "truongson ", "ysinh ", "nguyenxuan ", "baocaothang ", "quocson ",
            "thanhxuan ",
        ])
    func fileNames(_ keys: String) { expectTyped(keys, keys) }

    @Test(
        "digits are no marks in Telex",
        arguments: ["ISO27001 ", "ES2020 ", "Room101 ", "row2 ", "meet5 ", "saas2 ", "UCS2 "])
    func digits(_ keys: String) {
        expectTyped(keys, keys)
        expectTyped(keys, keys, simpleTelex)
    }

    @Test("Vietnamese wins where people type it so")
    func vietnameseWins() {
        expectTyped("car there did best uwas ", "cả thể đi bét ứa ")
        expectTyped("wng wowcs trwongf quosoc ", "ưng ước trường quốc ")
    }

    @Test("VNI digits count as their Telex keys; codes stay")
    func vniKeys() {
        expectTyped("lie65tk ", "liệtk ", Self.vni)
        expectTyped("d9u1ngg ", "đúngg ", Self.vni)
        for keys in ["map8 ", "top6 ", "ak47 ", "win7 ", "mp3 ", "here ", "covid19 "] {
            expectTyped(keys, keys, Self.vni)
        }
    }

    @Test("with restoring off nothing changes at the word end")
    func restoreOff() {
        expectTyped("was ", "ứa ", noRestore)
        expectTyped("meets ", "mết ", noRestore)
    }

    // MARK: - Every slip

    /// How far `a` is from `b`: letters to add, drop or change.
    static func distance(_ a: String, _ b: String) -> Int {
        let b = Array(b)
        var row = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var next = [i + 1]
            for (j, y) in b.enumerated() {
                next.append(min(row[j + 1] + 1, next[j] + 1, row[j] + (x == y ? 0 : 1)))
            }
            row = next
        }
        return row[b.count]
    }

    /// Two keys swapped, a key left out, typed twice, or its neighbour typed with it.
    static func slips(of keys: String) -> [String] {
        let k = Array(keys)
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].map(Array.init)
        var all: [String] = []
        for i in k.indices {
            all.append(String(k[..<i] + k[(i + 1)...]))
            all.append(String(k[...i] + k[i...]))
            if i + 1 < k.count {
                all.append(String(k[..<i] + [k[i + 1], k[i]] + k[(i + 2)...]))
            }
            for row in rows {
                guard let at = row.firstIndex(of: k[i]) else { continue }
                for near in [at - 1, at + 1] where row.indices.contains(near) {
                    all.append(String(k[...i] + [row[near]] + k[(i + 1)...]))
                }
            }
        }
        return all
    }

    /// The word end may give back the keys of a slip that looks English, but seldom.
    @Test func wordEndSeldomMakesASlipWorse() throws {
        let list = DictionarySweepTests.listDir.appendingPathComponent("gonhanh-vietnamese-22k.txt")
        var counts: [Substring: Int] = [:]
        for word in try String(contentsOf: list, encoding: .utf8)
            .precomposedStringWithCanonicalMapping.split(whereSeparator: { !$0.isLetter })
        { counts[word, default: 0] += 1 }
        let common = counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(400)
        var typedSlips = 0
        var worse: [String] = []
        for (word, _) in common {
            guard let syllable = SweepSyllable.parse(word), word.contains(where: { !$0.isASCII })
            else { continue }
            let keys = String(
                String.UnicodeScalarView(
                    SweepKeys.keys(syllable, .inlineToneEnd, .telex, .modern, .lower)))
            for slip in Self.slips(of: keys) {
                typedSlips += 1
                var t = Typist()
                t.type(slip)
                let shown = t.string
                t.type(" ")
                let ended = String(t.string.dropLast())
                if ended != shown,
                    Self.distance(ended, String(word)) > Self.distance(shown, String(word))
                {
                    worse.append("\(slip): \(shown) → \(ended)")
                }
            }
        }
        #expect(typedSlips > 5000)
        #expect(
            worse.count * 100 < typedSlips * 12,
            "\(worse.count) of \(typedSlips) slips: \(worse.prefix(20))")
    }
}
