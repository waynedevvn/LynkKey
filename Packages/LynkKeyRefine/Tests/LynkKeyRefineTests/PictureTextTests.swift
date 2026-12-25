import LynkKeyShared
import Testing

@testable import LynkKeyRefine

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Text in a picture (D47)")
struct PictureTextTests {
    private func piece(_ text: String, x: Double, y: Double) -> PictureText.Piece {
        .init(text: text, box: CGRect(x: x, y: y, width: 0.2, height: 0.04))
    }

    @Test("a dish and its price are one line, from the top down")
    func rows() {
        let text = PictureText.lines([
            piece("32.000đ", x: 0.7, y: 0.612), piece("Trà đào", x: 0.1, y: 0.5),
            piece("Bạc xỉu .........", x: 0.1, y: 0.61), piece("45.000đ", x: 0.7, y: 0.5),
        ])
        #expect(text == "Bạc xỉu  32.000đ\nTrà đào  45.000đ")
    }

    /// Rows in the middle of `ys`, as high as the letters of a chat.
    private func column(_ rows: [(String, Double)], height: Double = 0.025) -> [PictureText.Piece] {
        rows.map { .init(text: $0.0, box: CGRect(x: 0.1, y: $0.1, width: 0.3, height: height)) }
    }

    @Test("a wider gap than between lines parts what stands above and below it")
    func paragraphs() {
        let text = PictureText.lines(
            column([
                ("hacker", 0.85), ("Channel", 0.82), ("Notices", 0.73), ("https://t.me/a", 0.70),
                ("Guide", 0.64), ("https://a.cc/", 0.61), ("03:17", 0.58), ("Martha", 0.52),
                ("So fast", 0.49),
            ]))
        #expect(
            text == """
                hacker
                Channel

                Notices
                https://t.me/a

                Guide
                https://a.cc/
                03:17

                Martha
                So fast
                """)
    }

    @Test("rows evenly far apart stay one list")
    func evenRows() {
        let text = PictureText.lines(column([("Tea", 0.9), ("Coffee", 0.8), ("Milk", 0.7)]))
        #expect(text == "Tea\nCoffee\nMilk")
    }

    @Test("fine print cut by the edge of the picture is left out; other small text stays")
    func cutPrint() {
        let rows = column([
            ("Maximum Plan", 0.94), ("all accounts", 0.91), ("Tax not included", 0.88),
        ])
        let cut = column([("WEow Rosd Monb Par", 0.9925)], height: 0.007)
        let small = column([("Service 5%", 0.5)], height: 0.007)
        #expect(!PictureText.lines(rows + cut).contains("Rosd"))
        #expect(PictureText.lines(rows + small).hasSuffix("Service 5%"))
        #expect(PictureText.lines(cut) == "WEow Rosd Monb Par")
    }

    private let letters = PictureText.Look(coloured: 0, shaded: 0.13)

    private func heading(
        _ text: String, y: Double = 0.5, coloured: Double, shaded: Double
    ) -> PictureText.Piece {
        .init(
            text: text, box: CGRect(x: 0.1, y: y, width: 0.3, height: 0.025),
            lead: .init(coloured: coloured, shaded: shaded), rest: letters)
    }

    @Test(
        "an icon read as a sign is left out, by how its pixels look",
        arguments: [
            ("2 中转站", 0.17, 0.60, "中转站"), ("V Giá mới", 0.72, 0.66, "Giá mới"),
            ("h Shipping", 0, 0.38, "Shipping"), ("# 官方导航", 0.31, 0.29, "官方导航"),
            ("大中转站", 0.19, 0.13, "中转站"), ("OK Go", 0.13, 0.31, "Go"),
            // Text: in the colour of the rest, or a letter or a number in one of its own.
            ("2 cà phê", 0, 0.14, "2 cà phê"), ("3 Phở bò", 0.25, 0.12, "3 Phở bò"),
            ("大规模出售", 0, 0.12, "大规模出售"), ("Giá mới", 0.7, 0.7, "Giá mới"),
        ])
    func icons(text: String, coloured: Double, shaded: Double, expected: String) {
        #expect(
            PictureText.lines([heading(text, coloured: coloured, shaded: shaded)]) == expected)
    }

    @Test("numbers in boxes stay when they count from one")
    func numbering() {
        let steps = [("1 Open", 0.9), ("2 Pay", 0.8), ("V Done", 0.7)].map {
            heading($0.0, y: $0.1, coloured: 0.2, shaded: 0.35)
        }
        #expect(PictureText.lines(steps) == "1 Open\n2 Pay\nDone")
        #expect(PictureText.lines(Array(steps.dropFirst())) == "Pay\nDone")
    }

    @Test("an icon that is a piece of its own is told by the text after it")
    func iconAlone() {
        var icon = heading("3", coloured: 0.34, shaded: 0.85)
        icon.box = CGRect(x: 0.05, y: 0.5, width: 0.02, height: 0.025)
        icon.rest = nil
        #expect(PictureText.lines([icon, heading("Guide", coloured: 0, shaded: 0.1)]) == "Guide")
        #expect(PictureText.lines([icon]) == "3")
    }

    @Test("a look counts colours and shades")
    func look() {
        let (black, white): ([UInt8], [UInt8]) = ([0, 0, 0, 255], [255, 255, 255, 255])
        let (blue, grey): ([UInt8], [UInt8]) = ([0, 90, 255, 255], [128, 128, 128, 255])
        #expect(
            PictureText.Look(pixels: black + white + blue + grey)
                == .init(coloured: 0.25, shaded: 0.5))
        #expect(PictureText.Look(pixels: []) == .init(coloured: 0, shaded: 0))
        #expect(PictureText.Look(pixels: white + white) == .init(coloured: 0, shaded: 0))
    }

    @Test("no text, no lines")
    func none() { #expect(PictureText.lines([]).isEmpty) }
}
