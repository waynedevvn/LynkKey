import Foundation
import os

/// Names of keyboard layouts as the macOS menu bar shows them (D38).
/// `kTISPropertyLocalizedName` follows this process's language, which can differ from the
/// system's (D41), and would give "Mỹ" for the U.S. layout on an English system.
///
/// The names come from the layout bundle's `InfoPlist.loctable`, keyed by the layout's ID
/// without "com.apple.keylayout.", in the system's preferred languages; else TIS's name.
struct LayoutNames: Sendable {
    /// language ("en", "vi", "pt_BR") → name key ("US") → localized name.
    let table: [String: [String: String]]
    /// The user's preferred languages, most preferred first ("en-VN", "vi-VN").
    let languages: [String]

    static let sourceIDPrefix = "com.apple.keylayout."

    /// The name of the layout `sourceID`; `fallback` when the table has none for the user's
    /// languages.
    func displayName(sourceID: String, fallback: String) -> String {
        guard sourceID.hasPrefix(Self.sourceIDPrefix) else { return fallback }
        let key = String(sourceID.dropFirst(Self.sourceIDPrefix.count))
        for language in languages {
            for candidate in Self.candidates(for: language) {
                if let name = table[candidate]?[key], !name.isEmpty { return name }
            }
        }
        return fallback
    }

    /// Table languages to try for a preferred language, most specific first:
    /// "zh-Hans-CN" → zh_Hans_CN, zh_Hans, zh; "en-VN" → en_VN, en.
    static func candidates(for language: String) -> [String] {
        var parts = language.replacingOccurrences(of: "-", with: "_").split(separator: "_").map(
            String.init)
        var result: [String] = []
        while !parts.isEmpty {
            result.append(parts.joined(separator: "_"))
            parts.removeLast()
        }
        return result
    }

    // MARK: The real system

    static let layoutBundleTable = URL(
        fileURLWithPath:
            "/System/Library/Keyboard Layouts/AppleKeyboardLayouts.bundle/Contents/Resources/InfoPlist.loctable"
    )

    /// The global domain's language list, not this process's (D41).
    static func systemLanguages() -> [String] {
        CFPreferencesCopyValue(
            "AppleLanguages" as CFString, kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String] ?? []
    }

    /// Reads the layout bundle's table; empty when it cannot be read (then every name is TIS's).
    static func loadTable(from url: URL = layoutBundleTable) -> [String: [String: String]] {
        guard let data = try? Data(contentsOf: url),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: Any]
        else { return [:] }
        var table: [String: [String: String]] = [:]
        for (language, value) in plist {
            // Some tables also hold plural variants.
            if let entries = value as? [String: Any] {
                table[language] = entries.compactMapValues { $0 as? String }
            }
        }
        return table
    }

    /// Read once: the table does not change while the app runs.
    private static let loadedTable: [String: [String: String]] = {
        let table = loadTable()
        if table.isEmpty { Logger.app.error("event=system-names-unreadable table=keyboardLayouts") }
        return table
    }()

    /// On the real system; the language list is read at each call, since the user may change
    /// it.
    static func system() -> LayoutNames {
        LayoutNames(table: loadedTable, languages: systemLanguages())
    }
}
