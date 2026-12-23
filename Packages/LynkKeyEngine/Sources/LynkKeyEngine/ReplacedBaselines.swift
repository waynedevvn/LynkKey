/// Restore texts (D4 "Mốc khôi phục") from the baselines that double keys (D26) replaced
/// in the word being typed, oldest first, each with the keys typed after it. The oldest
/// starts at the word's start, a Backspace or a seed, so it is never dropped and it is
/// the longest.
///
/// Two slots are enough: only Telex "ooo" doubles without locking, a locked word has no
/// further double, and a valid prefix holds one "oo". A third push overwrites the newer
/// slot so the oldest stays.
struct ReplacedBaselines: Sendable {
    private var first = TextBuffer()
    private var second = TextBuffer()
    private(set) var count = 0

    var oldest: TextBuffer { first }

    subscript(index: Int) -> TextBuffer { index == 0 ? first : second }

    mutating func push(_ text: TextBuffer) {
        if count == 0 {
            first = text
            count = 1
        } else {
            second = text
            count = 2
        }
    }

    mutating func append(_ value: UInt32) {
        if count > 0 { first.append(value) }
        if count > 1 { second.append(value) }
    }

    mutating func removeAll() {
        first.removeAll()
        second.removeAll()
        count = 0
    }
}
