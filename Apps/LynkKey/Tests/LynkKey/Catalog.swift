import Foundation

/// The app's String Catalog as compiled into this target, for the tests: the views look
/// their text up in the test runner's `Bundle.main`, so the tests read a language here.
enum Catalog {
    /// The compiled `<language>.lproj` of the catalog (`en`, `vi`), or nil.
    static func bundle(_ language: String) -> Bundle? {
        Bundle.module.url(forResource: language, withExtension: "lproj").flatMap(Bundle.init(url:))
    }

    /// The catalog's text for `key` in `language`; the key itself when there is none.
    static func text(_ key: String, _ language: String) -> String {
        bundle(language)?.localizedString(forKey: key, value: nil, table: nil) ?? key
    }
}
