import LynkKeyEngine
import LynkKeyWindowsCore
import Testing

/// A text field as the text service drives it.
private struct Field {
    var composer: WordComposer
    /// The app's own text before the caret, without the composition.
    var text: String
    var tells = true

    init(_ options: PackedOptions = PackedOptions(), text: String = "", tells: Bool = true) {
        composer = WordComposer(options: options)
        self.text = text
        self.tells = tells
    }

    var shown: String { text + string(composer.text) }

    private func string(_ scalars: [Unicode.Scalar]) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    /// "⌫" deletes, "↩" is Return, "→" is any key that only leaves the word.
    mutating func type(_ keys: String) {
        for key in keys.unicodeScalars {
            let composed = string(composer.text)
            let edit: WordComposer.Edit
            switch key {
            case "⌫": edit = composer.backspace()
            case "↩": edit = composer.endWord()
            case "→": edit = composer.leave()
            default:
                let isWanted = composer.wants(key)
                let before = Array((tells ? text : "").unicodeScalars)
                edit = composer.type(key) { before }
                if edit.isConsumed { #expect(isWanted, "\(key) consumed but not announced") }
            }
            text = String(decoding: text.utf16.dropLast(edit.taken), as: UTF16.self)
            if edit.ends { text += edit.text.map(string) ?? composed }
            if !edit.isConsumed {
                switch key {
                case "⌫": if !text.isEmpty { text.removeLast() }
                case "↩": text += "\n"
                case "→": break
                default: text.unicodeScalars.append(key)
                }
            }
        }
    }
}

@Suite("The word being typed on Windows")
struct WordComposerTests {
    private func typed(
        _ keys: String, _ options: PackedOptions = PackedOptions(), after text: String = "",
        tells: Bool = true
    ) -> String {
        var field = Field(options, text: text, tells: tells)
        field.type(keys)
        return field.shown
    }

    @Test(
        "sentences, with English words among them",
        arguments: [
            ("tooi yeeu tieengs Vieetj.", "tôi yêu tiếng Việt."),
            ("chaof windows, car nhaf!", "chào windows, cả nhà!"),
            ("ddaay laf 123 ddoongf ", "đây là 123 đồng "),
            ("tooi↩ddi ", "tôi\nđi "), ("windows↩", "windows\n"),
            ("vieet→j ", "việt "), ("a, b", "a, b"), ("(ddos)", "(đó)"),
        ])
    func sentences(keys: String, text: String) { #expect(typed(keys) == text) }

    @Test(
        "backspace takes the last letter with its marks",
        arguments: [
            ("vieetj⌫⌫ ", "vi "), ("hoaf⌫f ", "hò "), ("a⌫", ""), ("a⌫⌫b", "b"),
            ("chaof ⌫⌫", "chà"),
        ])
    func backspace(keys: String, text: String) { #expect(typed(keys) == text) }

    @Test(
        "a mark goes onto the word before the caret (D20)",
        arguments: [
            ("hoc", "j ", "học "), ("Tôi hoc", "j", "Tôi học"), ("ca", "n ", "can "),
            ("foo", "bar ", "foobar "), ("#Hà", "Nooij ", "#HàNội "), ("xin ", "chaof ", "xin chào "),
            ("anh", "emx ", "anhẽm "),
        ])
    func typedWord(before: String, keys: String, text: String) {
        #expect(typed(keys, after: before) == text)
    }

    @Test("with that off, or in an app that tells nothing, a word starts anew")
    func newWord() {
        let off = PackedOptions(marksTypedWords: false)
        #expect(typed("j ", off, after: "hoc") == "hocj ")
        #expect(typed("j ", after: "hoc", tells: false) == "hocj ")
    }

    @Test("a run of letters longer than any word stays as typed")
    func longRun() {
        let run = String(repeating: "abcs", count: 40)
        #expect(typed(run + " tooi ") == run + " tôi ")
    }

    @Test("VNI")
    func vni() {
        let options = PackedOptions(engine: EngineOptions(inputMethod: .vni))
        #expect(typed("to6i ye6u tie6ng1 Vie6t5 2026 ", options) == "tôi yêu tiếng Việt 2026 ")
    }

    @Test("the options survive the registry; what was never written is the default")
    func packed() {
        for method in [EngineOptions.InputMethod.telex, .vni, .simpleTelex] {
            for advanced in [EngineOptions.Advanced.off, .consonantShortcuts, .allowZFWJ] {
                for bits in 0..<16 {
                    let options = PackedOptions(
                        engine: EngineOptions(
                            inputMethod: method, tonePlacement: bits & 1 == 0 ? .modern : .classic,
                            freeMarking: bits & 2 == 0, autoRestore: bits & 4 == 0,
                            advanced: advanced),
                        marksTypedWords: bits & 8 == 0)
                    #expect(PackedOptions(rawValue: options.rawValue) == options)
                }
            }
        }
        #expect(PackedOptions(rawValue: 0) == PackedOptions())
    }
}
