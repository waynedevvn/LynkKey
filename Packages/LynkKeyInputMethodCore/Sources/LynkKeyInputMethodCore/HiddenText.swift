import Foundation

/// A page that draws its own text and keeps it from input methods, as Google Docs: it gives a caret
/// and a text that are not the user's, and drops the marks of what is replaced in it, while marked
/// text is typed right.
public enum HiddenText {
    /// Whether a caret or selection may be that of such a page. Google Docs gives these three, the
    /// last one in a new document; an ordinary field only when it holds a character or nothing.
    static func looksHidden(_ selected: NSRange, in client: some InPlaceClient) -> Bool {
        switch (selected.location, selected.length) {
        case (1, 0), (0, 1): true
        case (0, 0):
            client.mayBePage && (client.text(in: NSRange(location: 0, length: 1))?.isEmpty ?? true)
        default: false
        }
    }

    /// The page gives back `word`, just typed, before the caret and the one or two characters typed
    /// since ("." and a space).
    static func shows(_ word: String, before caret: NSRange, in client: some InPlaceClient) -> Bool
    {
        let count = word.utf16.count
        guard count > 0, caret.length == 0, caret.location >= count else { return false }
        let read = min(caret.location, count + 2)
        guard
            let text = client.text(
                in: NSRange(location: caret.location - read, length: read))?
                .precomposedStringWithCanonicalMapping,
            let found = text.range(of: word, options: .backwards)
        else { return false }
        return !text[found.upperBound...].contains(where: \.isLetter)
    }

    /// Such pages are met in web browsers only; other apps are not asked.
    public static func mayBe(in bundleID: String) -> Bool {
        browsers.contains(bundleID) || bundleID.hasPrefix("com.google.Chrome.app.")
            || bundleID.hasPrefix("com.apple.Safari.WebApp.")
    }

    private static let browsers: Set<String> = [
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev",
        "com.google.Chrome.canary", "org.chromium.Chromium", "com.apple.Safari",
        "com.apple.SafariTechnologyPreview", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "company.thebrowser.dia", "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera", "ai.perplexity.comet", "com.openai.atlas",
    ]
}
