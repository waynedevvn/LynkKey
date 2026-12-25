import Testing

@testable import LynkKeyService

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("What Windows reads in a picture (D47)")
struct PictureReadingsTests {
    private func line(_ text: String, x: Double = 10, y: Double) -> PictureReadings.Line {
        .init(
            words: text.split(separator: " ").map(String.init), x: x, y: y, width: 80, height: 20)
    }

    private func text(_ readings: (String, String)...) -> String {
        PictureReadings(
            width: 400, height: 200,
            readings: readings.map { .init(language: $0.0, lines: [line($0.1, y: 40)]) }
        ).text
    }

    @Test("pixels from the top left: the dish and its price are one line, from the top down")
    func rows() throws {
        let json = """
            {"width":400,"height":200,"readings":[{"language":"en-US","lines":[
            {"words":["$6"],"x":300,"y":101,"width":30,"height":20},
            {"words":["$4"],"x":300,"y":42,"width":30,"height":20},
            {"words":["Iced","tea"],"x":10,"y":100,"width":80,"height":20},
            {"words":["Soup"],"x":10,"y":40,"width":80,"height":20}]}]}
            """
        let readings = try JSONDecoder().decode(PictureReadings.self, from: Data(json.utf8))
        #expect(readings.text == "Soup  $4\nIced tea  $6")
    }

    @Test("a script that was found is the one of the picture")
    func scripts() {
        #expect(text(("en-US", "Bom Beuep"), ("ru-RU", "Добрый вечер")) == "Добрый вечер")
        #expect(text(("en-US", "Good evening"), ("ru-RU", "Good evening")) == "Good evening")
        #expect(text(("en-US", "?1!lE"), ("ko-KR", "안녕 하세요")) == "안녕 하세요")
        #expect(
            text(("ja-JP", "Good evening to 日 all"), ("en-US", "Good evening to B all"))
                == "Good evening to B all")
    }

    @Test("Japanese by its kana, Chinese without, and neither with spaces between characters")
    func east() {
        let japanese = ("ja-JP", "お 茶 を く だ さ い")
        #expect(text(("zh-CN", "扫 茶 老 〈 店 艺 丨"), japanese) == "お茶をください")
        #expect(text(("ja-JP", "欢 迎 光 临"), ("zh-CN", "欢 迎 光 临 ， Lynk 店")) == "欢迎光临")
        #expect(text(("en-US", "XXR"), ("zh-CN", "欢 迎 ， Lynk 店")) == "欢迎， Lynk 店")
    }

    @Test("an icon read as a word is left out, by the look the app sends")
    func icon() throws {
        let json = """
            {"width":400,"height":200,"readings":[{"language":"en-US","lines":[
            {"words":["V","New","price"],"x":10,"y":20,"width":200,"height":20,
             "lead":{"coloured":0.7,"shaded":0.6},"rest":{"coloured":0,"shaded":0.1}}]}]}
            """
        let readings = try JSONDecoder().decode(PictureReadings.self, from: Data(json.utf8))
        #expect(readings.text == "New price")
    }

    @Test("of the Latin ones the reading with marks, else the first")
    func latin() {
        #expect(text(("en-US", "Creme brulee"), ("fr-FR", "Crème brûlée")) == "Crème brûlée")
        #expect(text(("en-US", "Good morning"), ("fr-FR", "Good moming")) == "Good morning")
        #expect(text(("ja-JP", "Menu")) == "Menu")
    }

    @Test("nothing read, no text")
    func none() {
        #expect(PictureReadings(width: 0, height: 0, readings: []).text.isEmpty)
        #expect(text(("en-US", ""), ("ja-JP", "")).isEmpty)
    }
}
