import Foundation
import LynkKeyShared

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

    /// Whether a page that nobody knows for one of these turns out to be: with `word` and more typed,
    /// its caret still stands behind the first character, and `word` is not there.
    static func provesHidden(
        _ word: String, _ selected: NSRange, in client: some InPlaceClient
    ) -> Bool {
        guard word.utf16.count >= 2, (selected.location, selected.length) == (1, 0),
            !shows(word, before: selected, in: client)
        else { return false }
        // The word begins there after all: an app that answers late.
        return client.text(in: NSRange(location: 0, length: 1)) != String(word.prefix(1))
    }

    /// Whether another field, after a click or a shortcut, may still be of a page that hides its text.
    static func mayStayHidden(_ selected: NSRange, in client: some InPlaceClient) -> Bool {
        [NSRange(location: 1, length: 0), NSRange(location: 0, length: 1)].contains(selected)
            && client.mayBePage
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
    public static func mayBe(in bundleID: String) -> Bool { BrowserPages.isBrowser(bundleID) }
}
