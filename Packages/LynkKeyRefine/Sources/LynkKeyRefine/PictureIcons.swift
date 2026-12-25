import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// An icon before a heading is read as a letter or a digit: 🔀 as "2", ✅ as "V", 📢 as "h". Its
/// pixels tell it apart: letters are of one colour on another, with a thin edge between the two.
extension PictureText {
    /// How a part of a picture looks, as shares of its pixels from 0 to 1.
    public struct Look: Equatable, Sendable, Decodable {
        /// Of a colour, neither grey, black nor white.
        public var coloured: Double
        /// Neither as light as the lightest nor as dark as the darkest.
        public var shaded: Double

        public init(coloured: Double, shaded: Double) {
            (self.coloured, self.shaded) = (coloured, shaded)
        }

        /// - Parameter pixels: four bytes each; red, green and blue in any order, then the rest.
        public init(pixels: [UInt8]) {
            let count = pixels.count / 4
            guard count > 0 else {
                self.init(coloured: 0, shaded: 0)
                return
            }
            var coloured = 0
            var shades = [Int](repeating: 0, count: 256)
            for start in stride(from: 0, to: count * 4, by: 4) {
                let (one, green, other) = (pixels[start], pixels[start + 1], pixels[start + 2])
                if max(one, green, other) - min(one, green, other) > 60 { coloured += 1 }
                shades[Int(green)] += 1
            }
            let darkest = shades.firstIndex { $0 > 0 } ?? 0
            let lightest = shades.lastIndex { $0 > 0 } ?? 0
            let edge = (lightest - darkest) / 5
            let shaded = shades[(darkest + edge)...(lightest - edge)].reduce(0, +)
            self.init(
                coloured: Double(coloured) / Double(count),
                // Of one colour alone, such as an empty part.
                shaded: edge == 0 ? 0 : Double(shaded) / Double(count))
        }
    }

    /// What an icon before `text` may have been read as: one sign, two before a space, or the first
    /// character of a script written without spaces. `text` itself when it is that short.
    public static func lead(of text: String) -> Range<String.Index>? {
        guard let first = text.first else { return nil }
        let word = text.prefix { $0 != " " }
        if word.count <= 2 { return word.startIndex..<word.endIndex }
        return isIdeograph(first) ? text.startIndex..<text.index(after: text.startIndex) : nil
    }

    static func withoutIcons(_ rows: [[Piece]]) -> [[String]] {
        var found: [[Range<String.Index>?]] = rows.map { row in
            row.indices.map { index in
                // An icon that is a piece of its own is compared with what stands after it.
                let next = index + 1 < row.count ? row[index + 1] : nil
                let piece = row[index]
                guard let lead = lead(of: piece.text), let look = piece.lead,
                    let letters = lead.upperBound == piece.text.endIndex
                        ? next?.rest ?? next?.lead : piece.rest,
                    isIcon(piece.text[lead], look, beside: letters)
                else { return nil }
                return lead
            }
        }
        // 1️⃣ 2️⃣ 3️⃣ look like icons too, but tell an order: they come with a first one.
        let signs = rows.indices.flatMap { row in
            rows[row].indices.compactMap { at in found[row][at].map { rows[row][at].text[$0] } }
        }
        if signs.contains(where: { $0 == "1" || $0 == "①" }) {
            for row in rows.indices {
                for at in rows[row].indices {
                    if let lead = found[row][at], rows[row][at].text[lead].allSatisfy(\.isNumber) {
                        found[row][at] = nil
                    }
                }
            }
        }
        return rows.indices.map { row in
            rows[row].indices.map { at in
                found[row][at].map { String(rows[row][at].text[$0.upperBound...]) }
                    ?? rows[row][at].text
            }
        }
    }

    private static func isIcon(_ sign: Substring, _ look: Look, beside letters: Look) -> Bool {
        if look.shaded >= 0.2, look.shaded >= letters.shaded * 1.7 { return true }
        // A letter or a number in a colour of its own is as likely meant as such.
        return !sign.contains { $0.isASCII && ($0.isLetter || $0.isNumber) }
            && look.coloured >= 0.1 && letters.coloured <= 0.03
    }

    private static func isIdeograph(_ character: Character) -> Bool {
        character.unicodeScalars.first.map { (0x3400...0x9FFF).contains($0.value) } ?? false
    }
}
