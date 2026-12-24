#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The answer to one request: the new text.
///
/// A list of the mistakes alone would be shorter, but models then miss more of them: 82 in 100
/// against 89 (`docs/superpowers/specs`, "Cách hỏi").
public struct RefineAnswer: Equatable, Sendable {
    public var text: String

    public init(text: String) { self.text = text }
}
