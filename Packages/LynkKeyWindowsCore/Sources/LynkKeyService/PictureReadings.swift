import LynkKeyRefine
import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// What the text recognition of Windows found in one picture. It reads one language at a time and
/// does not say which one fits, so it reads once for each language it has.
struct PictureReadings: Decodable {
    struct Line: Decodable {
        /// For Chinese and Japanese, Windows gives every character as a word.
        var words: [String]
        /// In pixels, down from the upper left.
        var x: Double
        var y: Double
        var width: Double
        var height: Double
        /// Of the first word and of those after it.
        var lead: PictureText.Look?
        var rest: PictureText.Look?
    }

    struct Reading: Decodable {
        /// A tag such as "en-US".
        var language: String
        var lines: [Line]
    }

    /// Of the picture, in pixels.
    var width: Double
    var height: Double
    /// The languages of the user first.
    var readings: [Reading]

    /// Of the reading in the language of the picture.
    var text: String {
        guard width > 0, height > 0 else { return "" }
        let found = readings.compactMap { reading -> Found? in
            let text = PictureText.lines(reading.lines.map(piece))
            return text.isEmpty ? nil : Found(language: reading.language, text: text)
        }
        return Self.best(found)?.text ?? ""
    }

    private func piece(_ line: Line) -> PictureText.Piece {
        .init(
            text: Self.joined(line.words),
            box: CGRect(
                x: line.x / width, y: 1 - (line.y + line.height) / height,
                width: line.width / width, height: line.height / height),
            lead: line.lead, rest: line.rest)
    }

    private static func joined(_ words: [String]) -> String {
        words.reduce(into: "") { line, word in
            if let last = line.unicodeScalars.last, let first = word.unicodeScalars.first,
                !(Script.isUnspaced(last) && Script.isUnspaced(first))
            {
                line += " "
            }
            line += word
        }
    }

    // MARK: - The language of the picture

    private struct Found {
        var text: String
        var script: Script
        /// Scripts among the letters, from 0 to 1.
        private var shares: [Script: Double]
        /// Letters that English does not have.
        var marks: Int

        init(language: String, text: String) {
            self.text = text
            script = Script(language: language)
            let letters = text.unicodeScalars.filter(\.properties.isAlphabetic)
            marks = letters.count { !$0.isASCII }
            shares = Dictionary(grouping: letters, by: Script.init(letter:))
                .mapValues { Double($0.count) / Double(letters.count) }
        }

        func share(_ scripts: Script...) -> Double {
            scripts.reduce(0) { $0 + shares[$1, default: 0] }
        }
    }

    /// Below this a script is a few letters misread from another one.
    private static let leastShare = 0.2

    /// A recognizer of Latin letters makes Latin letters of everything, while the others also read
    /// Latin: another script that was found is really there. Kana tell Japanese from Chinese.
    private static func best(_ found: [Found]) -> Found? {
        func most(_ readings: [Found], _ value: (Found) -> Double) -> Found? {
            readings.reduce(nil) { best, next in
                best.map { value(next) > value($0) } ?? true ? next : best
            }
        }
        let others = found.filter { $0.script != .latin }
        if let own = most(others.filter { $0.script != .han }, { $0.share($0.script) }),
            own.share(own.script) >= leastShare
        {
            return own
        }
        if let east = most(others, { $0.share(.han, .kana) }), east.share(.han, .kana) >= leastShare
        {
            return east
        }
        let latin = found.filter { $0.script == .latin }
        // The recognizer of English drops the marks of French, that of French keeps them.
        return most(latin.isEmpty ? found : latin) { Double($0.marks) }
    }
}

private enum Script {
    case latin, han, kana, hangul, cyrillic, greek, arabic

    /// - Parameter language: a tag such as "sr-Cyrl-RS".
    init(language: String) {
        let parts = language.lowercased().split(separator: "-")
        self =
            switch parts.first {
            case "zh": .han
            case "ja": .kana
            case "ko": .hangul
            case "ru", "uk", "bg", "be", "mk": .cyrillic
            case "sr" where parts.contains("cyrl"): .cyrillic
            case "el": .greek
            case "ar", "fa", "ur": .arabic
            default: .latin
            }
    }

    init(letter: Unicode.Scalar) {
        self =
            switch letter.value {
            case 0x3040...0x30FF, 0x31F0...0x31FF, 0xFF66...0xFF9F: .kana
            case 0x2E80...0x2FDF, 0x3005...0x3007, 0x3400...0x4DBF, 0x4E00...0x9FFF,
                0xF900...0xFAFF,
                0x20000...0x3FFFF:
                .han
            case 0x1100...0x11FF, 0x3130...0x318F, 0xAC00...0xD7AF: .hangul
            case 0x0400...0x052F: .cyrillic
            case 0x0370...0x03FF, 0x1F00...0x1FFF: .greek
            case 0x0600...0x077F, 0xFB50...0xFDFF, 0xFE70...0xFEFF: .arabic
            default: .latin
            }
    }

    /// Chinese and Japanese, with their punctuation, have no spaces.
    static func isUnspaced(_ letter: Unicode.Scalar) -> Bool {
        switch letter.value {
        case 0x3000...0x303F, 0xFF00...0xFF60: true
        default: [.han, .kana].contains(Script(letter: letter))
        }
    }
}
