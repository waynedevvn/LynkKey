#if canImport(AppKit)
    import AppKit

    public typealias KeyModifiers = NSEvent.ModifierFlags
#else
    /// The modifiers of a `KeyShortcut`, with the values macOS gives them, so that settings read
    /// the same everywhere.
    public struct KeyModifiers: OptionSet, Sendable {
        public let rawValue: UInt

        public init(rawValue: UInt) { self.rawValue = rawValue }

        public static let capsLock = KeyModifiers(rawValue: 1 << 16)
        public static let shift = KeyModifiers(rawValue: 1 << 17)
        public static let control = KeyModifiers(rawValue: 1 << 18)
        public static let option = KeyModifiers(rawValue: 1 << 19)
        public static let command = KeyModifiers(rawValue: 1 << 20)
    }
#endif
