import Foundation

/// D4 "Chữ đọc được", written for the tests from the rule rather than from the engine: the keys
/// show marks typed on purpose, and the word reads as a syllable.
enum LooseOracle {
    static func keeps(keys: String, shown: String) -> Bool {
        let keys = keys.lowercased()
        let word = shown.lowercased().precomposedStringWithCanonicalMapping
        let asked = "^d[d9]|.w|.aa|[iy]ee|uoo|[aeiouy][1-5]?[678]|[ăơư]"
        guard keys.range(of: asked, options: .regularExpression) != nil,
            word.range(of: "[ăâêôơưđ]", options: .regularExpression) != nil
                || word.decomposedStringWithCanonicalMapping.range(
                    of: "[\u{302}\u{306}\u{31B}]", options: .regularExpression) != nil
        else { return false }
        // Without its tone, the word is an initial, one to three vowels and a final.
        let toneless = String(
            String.UnicodeScalarView(
                word.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
                    ![0x300, 0x301, 0x303, 0x309, 0x323].contains($0.value)
                })
        ).precomposedStringWithCanonicalMapping
        let initial =
            "(b|c|ch|d|dz|đ|g|gh|gi|h|k|kh|kr|l|m|n|ng|ngh|nh|p|ph|qu|r|s|t|th|tr|v|x|[fjwz])"
        let final = "(c|ch|g|h|k|m|n|ng|nh|p|t)?"
        return toneless.range(
            of: "^\(initial)[aăâeêioôơuưy]{1,3}\(final)$", options: .regularExpression) != nil
    }
}
