#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// When suggestions leave the writer alone: after Esc for the rest of that message, and after one
/// was taken until more is written.
public struct HintRest: Equatable, Sendable {
    private var refused: String?
    private var taken: String?

    /// A message edited after Esc still begins about as it did.
    private static let beginning = 12

    public init() {}

    public mutating func refuse(_ text: String) { refused = text }
    public mutating func take(_ text: String) { taken = Self.trimmed(text) }

    /// Return was pressed: what comes next is another message.
    public mutating func sent() { self = HintRest() }

    /// Whether to suggest anything for `text`.
    public mutating func allows(_ text: String) -> Bool {
        if let refused {
            let (old, new) = (refused.prefix(Self.beginning), text.prefix(Self.beginning))
            if refused.hasPrefix(new) || text.hasPrefix(old) { return false }
            self.refused = nil
        }
        return taken != Self.trimmed(text)
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
