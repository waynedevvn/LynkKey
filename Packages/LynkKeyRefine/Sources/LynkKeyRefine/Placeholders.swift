import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Lines such as "[Your name]", which AI puts under a letter although told not to.
enum Placeholders {
    static func removed(from text: String) -> String {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        lines.removeAll { line in
            let line = line.trimmingCharacters(in: .whitespaces)
            return line.count > 2 && line.first == "[" && line.last == "]"
                && !line.dropFirst().dropLast().contains(where: { "[]".contains($0) })
        }
        while lines.last?.allSatisfy(\.isWhitespace) == true { lines.removeLast() }
        // Every line was one: better the answer as it came.
        return lines.isEmpty ? text : lines.joined(separator: "\n")
    }
}

extension RefineAction {
    /// Writes a new text instead of changing the one there.
    var writes: Bool {
        switch self {
        case .compose, .reply, .ask: true
        default: false
        }
    }
}
