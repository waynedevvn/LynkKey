/// A short run of Unicode scalars stored inline, so no key allocates
/// (docs/internal/Architecture.md, section "LynkKeyEngine").
///
/// `InlineArray` needs macOS 26 and Lynk Key targets macOS 14 (D1). The capacity fits a
/// restore of `VietEngine.rawCapacity` keys plus the word-ending key.
public struct TextBuffer: Sendable, RandomAccessCollection, Equatable, CustomStringConvertible {
    public static let capacity = 32

    @usableFromInline var storage = SIMD32<UInt32>()
    @usableFromInline var length: Int = 0

    public init() {}

    /// The first `capacity` of `scalars`.
    public init(_ scalars: some Sequence<Unicode.Scalar>) {
        for scalar in scalars.prefix(TextBuffer.capacity) { append(scalar.value) }
    }

    public var startIndex: Int { 0 }
    public var endIndex: Int { length }

    public subscript(position: Int) -> Unicode.Scalar {
        precondition(position >= 0 && position < length, "TextBuffer index out of range")
        // Storage only ever holds values that came from valid scalars.
        return Unicode.Scalar(storage[position]) ?? "\u{FFFD}"
    }

    @inlinable func value(at position: Int) -> UInt32 { storage[position] }

    @inlinable mutating func append(_ value: UInt32) {
        precondition(length < TextBuffer.capacity, "TextBuffer overflow")
        storage[length] = value
        length += 1
    }

    @inlinable mutating func removeAll() {
        storage = SIMD32<UInt32>()
        length = 0
    }

    public static func == (lhs: TextBuffer, rhs: TextBuffer) -> Bool {
        if lhs.length != rhs.length { return false }
        var i = 0
        while i < lhs.length {
            if lhs.storage[i] != rhs.storage[i] { return false }
            i += 1
        }
        return true
    }

    /// For tests and debugging; not on the hot path.
    public var description: String {
        var s = String.UnicodeScalarView()
        for scalar in self { s.append(scalar) }
        return String(s)
    }
}

/// What the input method should do with the key it just passed to the engine.
public enum Action: Sendable, Equatable {
    /// Nothing to replace: the key's own character, if any, goes in unchanged (N3).
    case passThrough
    /// Replace the `deleteCount` scalars before the cursor with `insert` in one
    /// `insertText(_:replacementRange:)` call (N3); `insert` includes the key's own
    /// character, such as a word-ending Space.
    ///
    /// `deleteCount` equals the UTF-16 length except for a word seeded (D20) from
    /// decomposed text, which the IMK layer must measure itself.
    case replace(deleteCount: Int, insert: TextBuffer)
}
