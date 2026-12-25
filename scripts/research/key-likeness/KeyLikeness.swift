// Scores every three keys in a row: how much likelier they are in the Telex keys of a Vietnamese word
// than in an English one. make.sh, next to this file, tells what it reads and writes.
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

guard CommandLine.arguments.count == 5 else { fail("KeyLikeness VIETNAMESE HEADERS SWIFT JS") }
let paths = Array(CommandLine.arguments.dropFirst())

func text(_ path: String) -> String {
    guard let data = FileManager.default.contents(atPath: path) else {
        fail("Không đọc được \(path)")
    }
    return String(decoding: data, as: UTF8.self)
}

/// a…z are 0…25; 26 stands before the first key and after the last.
let edge = 26
let size = 27

struct Counts {
    var three = [Double](repeating: 0, count: size * size * size)

    mutating func add(_ word: some Sequence<UInt8>, _ weight: Double) {
        var (a, b) = (edge, edge)
        for key in word.map({ Int($0) - 97 }) + [edge] {
            three[(a * size + b) * size + key] += weight
            (a, b) = (b, key)
        }
    }

    /// The logarithm of how likely the third key is after the first two, with the likelihood after
    /// the second alone where there is little to go by. `slips` is the share of keys hit by mistake.
    func likelihoods(slips: Double) -> [Double] {
        var two = [Double](repeating: 0, count: size * size)
        var after = two
        var one = [Double](repeating: 0, count: size)
        for a in 0..<size {
            for b in 0..<size {
                for c in 0..<size {
                    let n = three[(a * size + b) * size + c]
                    two[a * size + b] += n
                    after[b * size + c] += n
                    one[b] += n
                }
            }
        }
        return three.indices.map { i in
            let (ab, b, c) = (i / size, i / size % size, i % size)
            let short = (after[b * size + c] + 0.02) / (one[b] + 0.6)
            let long = (three[i] + 2 * short) / (two[ab] + 2)
            return log((1 - slips) * long + slips / Double(size))
        }
    }
}

// MARK: - Vietnamese

let marks: [Character: String] = [
    "ă": "aw", "â": "aa", "ê": "ee", "ô": "oo", "ơ": "ow", "ư": "uw", "đ": "dd",
]
let tones: [Unicode.Scalar: String] = [
    "\u{301}": "s", "\u{300}": "f", "\u{309}": "r", "\u{303}": "x", "\u{323}": "j",
]

/// The ways people type a syllable, each with its share: marks at once and the tone at the end or
/// at its vowel; and, less often, marks at the end or "ư" as one w.
func typings(_ syllable: String) -> [(String, Double)] {
    var letters: [String] = []
    var plain = ""
    var late = ""
    var tone = ""
    var toneAt = 0
    for character in syllable {
        var bare = String.UnicodeScalarView()
        for scalar in String(character).decomposedStringWithCanonicalMapping.unicodeScalars {
            if let key = tones[scalar] {
                (tone, toneAt) = (key, letters.count)
            } else {
                bare.append(scalar)
            }
        }
        let letter = String(bare).precomposedStringWithCanonicalMapping
        let keys = marks[Character(letter)] ?? letter
        letters.append(keys)
        if keys.count == 2, letter != "đ" {
            plain += keys.prefix(1)
            if !late.hasSuffix("w") { late += keys.suffix(1) }
        } else {
            plain += keys
        }
    }
    var atVowel = letters
    if !tone.isEmpty { atVowel[toneAt] += tone }
    let atOnce = letters.joined().replacingOccurrences(of: "uwow", with: "uow")
    var all = [(atOnce + tone, 1.0)]
    if !tone.isEmpty { all.append((atVowel.joined(), 1)) }
    if !late.isEmpty { all.append((plain + late + tone, 0.3)) }
    if !atOnce.hasPrefix("uw"), atOnce.contains("uw") {
        all.append((atOnce.replacingOccurrences(of: "uw", with: "w") + tone, 0.3))
    }
    return all
}

var syllables: [String: Double] = [:]
for word in text(paths[0]).lowercased().precomposedStringWithCanonicalMapping
    .split(whereSeparator: { !$0.isLetter })
{
    syllables[String(word), default: 0] += 1
}
var vietnamese = Counts()
for (syllable, count) in syllables {
    for (keys, share) in typings(syllable) where keys.utf8.allSatisfy({ (97...122).contains($0) }) {
        vietnamese.add(keys.utf8, share * count.squareRoot())
    }
}

// MARK: - English

/// The words of prose and code, "camelCase" as two.
func countWords(
    under directory: String, matching: (String) -> Bool, into counts: inout [[UInt8]: Double]
) {
    guard let files = FileManager.default.enumerator(atPath: directory) else {
        fail("Không có \(directory)")
    }
    for case let name as String in files where matching(name) {
        guard let data = FileManager.default.contents(atPath: directory + "/" + name)
        else { continue }
        var word: [UInt8] = []
        var wasLower = false
        for byte in data + [0] {
            let isLower = (97...122).contains(byte)
            let isUpper = (65...90).contains(byte)
            if !(isLower || isUpper) || (isUpper && wasLower) {
                if word.count > 1 { counts[word, default: 0] += 1 }
                word.removeAll(keepingCapacity: true)
            }
            if isLower || isUpper { word.append(byte | 0x20) }
            wasLower = isLower
        }
    }
}

var written: [[UInt8]: Double] = [:]
countWords(under: "/usr/share/man", matching: { $0.contains("/") }, into: &written)
countWords(under: paths[1], matching: { $0.hasSuffix(".h") }, into: &written)

var english = Counts()
func add(list: String, _ weight: Double, plural: Double = 0) {
    for word in Set(text("/usr/share/dict/" + list).lowercased().split(separator: "\n")) {
        let keys = Array(word.utf8)
        guard keys.allSatisfy({ (97...122).contains($0) }) else { continue }
        english.add(keys, weight)
        if plural > 0, !"sxyzh".utf8.contains(keys.last ?? 0) {
            english.add(keys + [115], plural)
        }
    }
}
add(list: "web2", 1, plural: 1 / 3)
add(list: "propernames", 2)
for (word, count) in written where count > 1 { english.add(word, min(4, log(1 + count) / 2)) }

// MARK: - The table

// Quarters from -6 to 6 as the 49 characters from "#" to "S": none needs an escape.
let scores = zip(
    vietnamese.likelihoods(slips: 0.1), english.likelihoods(slips: 0.01)
).map { min(6, max(-6, $0 - $1)) }
let characters = scores.map { UInt8(35 + 24 + ($0 * 4).rounded()) }
let rows = stride(from: 0, to: characters.count, by: 81).map {
    String(decoding: characters[$0..<$0 + 81], as: UTF8.self)
}
let made = "// Made by scripts/research/key-likeness/make.sh; do not edit.\n"
let swift = """
    \(made)
    /// How much likelier three keys in a row are in a Vietnamese word typed in Telex than in an English
    /// one, as a logarithm: a character for each three of a…z and the word's edge, quarters around ";".
    let keyLikenessTable: StaticString = \"""
        \(rows.joined(separator: "\n    "))
        \"""

    """
let js = """
    \(made)
    // What KeyLikenessTable.swift of LynkKeyEngine holds.
    export const LIKENESS = `
    \(rows.joined(separator: "\n"))
    `.replaceAll("\\n", "");

    """
do {
    try swift.write(toFile: paths[2], atomically: true, encoding: .utf8)
    try js.write(toFile: paths[3], atomically: true, encoding: .utf8)
} catch { fail("\(error)") }
