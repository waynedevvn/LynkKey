import Foundation

extension String {
    /// Whether `query` occurs in the string, ignoring case and diacritics, as people type
    /// without marks. "đ" also reads as "d": it is a letter of its own, which diacritic
    /// folding keeps.
    func searchContains(_ query: String) -> Bool {
        func fold(_ s: String) -> String {
            s.folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil
            )
            .replacingOccurrences(of: "đ", with: "d")
        }
        return fold(self).contains(fold(query))
    }
}
