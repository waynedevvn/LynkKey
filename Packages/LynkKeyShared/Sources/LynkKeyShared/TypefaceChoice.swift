#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Which typeface Lynk Key's own windows use, and which ones the user can choose from (D25).
public enum TypefaceChoice {
    /// What a typeface must have to be offered: letters with both a tone mark and another mark are
    /// the ones most typefaces lack.
    public static let vietnameseLetters = "ađơữặỗ"

    /// The family to use where the settings say `chosen`; nil for the usual one.
    public static func family(chosen: String, isInstalled: (String) -> Bool) -> String? {
        chosen.isEmpty || !isInstalled(chosen) ? nil : chosen
    }

    #if !canImport(FoundationEssentials)
        /// The families to choose from, in order. Those with a dot are parts of macOS, not for the user.
        public static func offered(
            _ installed: [String], writesVietnamese: (String) -> Bool
        ) -> [String] {
            Set(installed).filter { !$0.hasPrefix(".") && writesVietnamese($0) }
                .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        }
    #endif

    /// `offered` with the one in use, which the list must have to show it.
    public static func listed(_ offered: [String], current: String) -> [String] {
        current.isEmpty || offered.contains(current) ? offered : [current] + offered
    }
}
