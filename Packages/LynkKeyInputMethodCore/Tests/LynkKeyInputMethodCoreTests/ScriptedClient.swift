import Foundation

@testable import LynkKeyInputMethodCore

/// Records the calls in-place mode makes and answers each at once with what the test
/// sets before the key: the position and the text before it, as logged by the app.
/// `selected`: the length of the selection the answer reports; `before` ends where it ends.
final class ScriptedClient: InPlaceClient {
    var answer = (location: 0, before: "")
    var selected = 0
    private(set) var selections = 0, reads = 0
    private(set) var inserts: [(text: String, range: NSRange)] = []

    func selectedRange() -> NSRange {
        selections += 1
        return NSRange(location: answer.location, length: selected)
    }

    func text(in range: NSRange) -> String? {
        reads += 1
        let before = units(answer.before)
        guard range.location + range.length == answer.location + selected,
            range.length <= before.count
        else { return nil }
        return String(decoding: before.suffix(range.length), as: UTF16.self)
    }

    func insertText(_ text: String, replacementRange: NSRange) {
        inserts.append((text, replacementRange))
    }
    func pause(_ seconds: TimeInterval) { waitClock += seconds }
    private(set) var waitClock: TimeInterval = 0
}
