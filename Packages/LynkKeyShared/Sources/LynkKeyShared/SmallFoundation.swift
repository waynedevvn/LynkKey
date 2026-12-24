// What the core uses of the whole Foundation, for Windows, under the same names. The whole one brings
// 40 MB of data on the languages of the world; `FoundationEssentials` has the rest that is needed.
#if canImport(FoundationEssentials)
    import Dispatch
    import FoundationEssentials
    @_spi(_Unicode) import Swift

    // MARK: - Ranges in UTF-16 units

    public struct NSRange: Hashable, Sendable {
        public var location: Int
        public var length: Int
        public var lowerBound: Int { location }
        public var upperBound: Int { location + length }

        public init(location: Int, length: Int) {
            (self.location, self.length) = (location, length)
        }

        public init(_ range: Range<String.Index>, in text: some StringProtocol) {
            location = text.utf16.distance(from: text.utf16.startIndex, to: range.lowerBound)
            length = text.utf16.distance(from: range.lowerBound, to: range.upperBound)
        }
    }

    // MARK: - Places on the screen

    public typealias CGFloat = Double

    public struct CGPoint: Hashable, Codable, Sendable {
        public var x: Double
        public var y: Double
        public init(x: Double, y: Double) { (self.x, self.y) = (x, y) }
    }

    /// Never of a negative size here.
    public struct CGRect: Hashable, Sendable {
        public var minX: Double
        public var minY: Double
        public var width: Double
        public var height: Double
        public var midX: Double { minX + width / 2 }
        public var midY: Double { minY + height / 2 }
        public var maxX: Double { minX + width }
        public var maxY: Double { minY + height }
        public var isEmpty: Bool { width <= 0 || height <= 0 }

        public init(x: Double, y: Double, width: Double, height: Double) {
            (minX, minY, self.width, self.height) = (x, y, width, height)
        }

        public init(x: Int, y: Int, width: Int, height: Int) {
            self.init(
                x: Double(x), y: Double(y), width: Double(width), height: Double(height))
        }

        public func union(_ other: CGRect) -> CGRect {
            let (left, top) = (min(minX, other.minX), min(minY, other.minY))
            return CGRect(
                x: left, y: top, width: max(maxX, other.maxX) - left,
                height: max(maxY, other.maxY) - top)
        }

        public func contains(_ point: CGPoint) -> Bool {
            point.x >= minX && point.x < maxX && point.y >= minY && point.y < maxY
        }
    }

    // MARK: - Characters

    public struct CharacterSet: Sendable {
        let has: @Sendable (Unicode.Scalar) -> Bool

        public static let whitespaces = CharacterSet {
            $0 == "\t" || $0.properties.generalCategory == .spaceSeparator
        }
        public static let whitespacesAndNewlines = CharacterSet {
            ("\n"..."\r").contains($0) || ["\u{85}", "\u{2028}", "\u{2029}"].contains($0)
                || whitespaces.has($0)
        }

        init(_ has: @escaping @Sendable (Unicode.Scalar) -> Bool) { self.has = has }

        public init(charactersIn text: String) {
            let all = Set(text.unicodeScalars)
            has = { all.contains($0) }
        }

        public func union(_ other: CharacterSet) -> CharacterSet {
            CharacterSet { [has] in has($0) || other.has($0) }
        }
    }

    extension StringProtocol {
        public func trimmingCharacters(in set: CharacterSet) -> String {
            let all = String(self).unicodeScalars
            guard let first = all.firstIndex(where: { !set.has($0) }),
                let last = all.lastIndex(where: { !set.has($0) })
            else { return "" }
            return String(all[first...last])
        }

        public var decomposedStringWithCanonicalMapping: String {
            var scalars = String.UnicodeScalarView()
            scalars.append(contentsOf: String(self)._nfd)
            return String(scalars)
        }

        public var precomposedStringWithCanonicalMapping: String {
            var scalars = String.UnicodeScalarView()
            scalars.append(contentsOf: String(self)._nfc)
            return String(scalars)
        }
    }

    // MARK: - Threads

    public final class NSLock: Sendable {
        private let turn = DispatchSemaphore(value: 1)
        public init() {}

        public func withLock<Result>(_ body: () throws -> Result) rethrows -> Result {
            turn.wait()
            defer { turn.signal() }
            return try body()
        }
    }
#else
    import Foundation
#endif

extension NSRange {
    /// Whether they have a unit in common.
    public func overlaps(_ other: NSRange) -> Bool {
        max(location, other.location) < min(upperBound, other.upperBound)
    }
}

extension StringProtocol {
    /// The letters without their marks; đ keeps its bar.
    public var withoutMarks: String {
        #if canImport(FoundationEssentials)
            var scalars = String.UnicodeScalarView()
            scalars.append(
                contentsOf: String(self)._nfd.filter {
                    $0.properties.generalCategory != .nonspacingMark
                })
            return String(scalars)
        #else
            folding(options: .diacriticInsensitive, locale: nil)
        #endif
    }
}

extension String {
    private func place(_ range: NSRange) -> Range<Index> {
        let start = utf16.index(utf16.startIndex, offsetBy: range.location)
        return start..<utf16.index(start, offsetBy: range.length)
    }

    /// The part of the text at `range`, which is in it.
    public func at(_ range: NSRange) -> String { String(self[place(range)]) }

    public mutating func replace(_ range: NSRange, with text: String) {
        replaceSubrange(place(range), with: text)
    }
}
