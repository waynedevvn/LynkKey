import Testing

@testable import LynkKeyEngine

@Suite("Words that begin with dd, and abbreviations (D4, D31)")
struct AbbreviationTests {
    static let telex: [(String, String)] = [
        ("ddc ", "đc "), ("DDC ", "ĐC "), ("Ddc,", "Đc,"), ("ddt ", "đt "), ("ddkm ", "đkm "),
        ("ddhqg ", "đhqg "), ("dds ", "đs "), ("ddl ", "đl "), ("ddoc ", "ddoc "),
        ("ddress ", "ddress "),
        ("ddax ", "đã "), ("dduwowcj ", "được "), ("khoong ddc ", "không đc "),
        ("dcd ", "đc "), ("dkd ", "đk "), ("dhd ", "đh "),
        // The letters as typed: a doubled key gives them back.
        ("dddc ", "ddc "), ("dddr ", "ddr "), ("dcdd ", "dcd "),
        // A d typed later is English as often as not: restored.
        ("DVD ", "DVD "), ("dtd ", "dtd "), ("dnd ", "dnd "), ("dedicated ", "dedicated "),
        ("divided ", "divided "), ("dc ", "dc "), ("dhcp ", "dhcp "), ("add ", "add "),
        ("HDD ", "HDD "), ("ddi ", "đi "), ("did ", "đi "),
        // dz is an initial (D31).
        ("xif dzachs ", "xì dzách "), ("dzacsh ", "dzách "), ("dzoo ", "dzô "), ("dzui ", "dzui "),
        ("adze ", "adze "),
    ]

    @Test("Telex", arguments: telex)
    func telexKeys(keys: String, text: String) {
        #expect(typed(keys) == text)
    }

    @Test("VNI", arguments: [("d9c ", "đc "), ("dc9 ", "đc "), ("d9t ", "đt "), ("dvd ", "dvd ")])
    func vni(keys: String, text: String) {
        #expect(typed(keys, EngineOptions(inputMethod: .vni)) == text)
    }

    @Test("one ⌫ more or less")
    func backspace() {
        #expect(typed("ddc⌫") == "đ")
        #expect(typed("ddc⌫i ") == "đi ")
        #expect(typed("ddcs⌫ ") == "đc ")
    }
}
