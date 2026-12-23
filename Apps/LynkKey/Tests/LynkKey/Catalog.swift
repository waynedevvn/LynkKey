import Foundation

/// The app's String Catalog as compiled into this target, for the tests: the views look
/// their text up in the test runner's `Bundle.main`, so the tests read a language here.
enum Catalog {
    /// The `<language>.lproj` of the catalog (`en`, `vi`), or nil.
    static func bundle(_ language: String) -> Bundle? {
        (Bundle.module.url(forResource: language, withExtension: "lproj")
            ?? uncompiled?.appendingPathComponent("\(language).lproj"))
            .flatMap(Bundle.init(url:))
    }

    /// The catalog's text for `key` in `language`; the key itself when there is none.
    static func text(_ key: String, _ language: String) -> String {
        bundle(language)?.localizedString(forKey: key, value: nil, table: nil) ?? key
    }

    /// SwiftPM of some Xcode versions copies the catalog's link without compiling it. The texts of
    /// the file beside this one are then written to `.lproj` folders; none has plural forms.
    private static let uncompiled: URL? = {
        struct Source: Decodable {
            struct Entry: Decodable { var localizations: [String: Localization]? }
            struct Localization: Decodable { var stringUnit: Unit? }
            struct Unit: Decodable { var value: String }
            var strings: [String: Entry]
        }
        guard
            let data = try? Data(
                contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                    .appendingPathComponent("Localizable.xcstrings")),
            let source = try? JSONDecoder().decode(Source.self, from: data)
        else { return nil }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("lynkkey-tests-\(ProcessInfo.processInfo.processIdentifier)")
        for language in ["en", "vi"] {
            let texts = source.strings.compactMapValues {
                $0.localizations?[language]?.stringUnit?.value
            }
            let lproj = folder.appendingPathComponent("\(language).lproj")
            try? FileManager.default.createDirectory(at: lproj, withIntermediateDirectories: true)
            try? PropertyListEncoder().encode(texts)
                .write(to: lproj.appendingPathComponent("Localizable.strings"))
        }
        return folder
    }()
}
