#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// How a reader would take a text (D46): the AI answers in lines that begin with a part's name.
public struct ReaderView: Equatable, Sendable {
    public enum Part: String, CaseIterable, Sendable { case tone, takeaway, unclear, better }

    /// Only the parts the AI had something to say about, in the order of `Part`.
    public let parts: [(part: Part, text: String)]

    public init?(_ answer: String) {
        var found: [Part: String] = [:]
        for line in answer.split(whereSeparator: \.isNewline) {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].lowercased().filter(\.isLetter)
            let text = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            guard let part = Part(rawValue: name), text.contains(where: \.isLetter) else {
                continue
            }
            found[part] = text
        }
        parts = Part.allCases.compactMap { part in found[part].map { (part, $0) } }
        if parts.isEmpty { return nil }
    }

    public static func == (a: ReaderView, b: ReaderView) -> Bool {
        a.parts.map(\.part) == b.parts.map(\.part) && a.parts.map(\.text) == b.parts.map(\.text)
    }
}
