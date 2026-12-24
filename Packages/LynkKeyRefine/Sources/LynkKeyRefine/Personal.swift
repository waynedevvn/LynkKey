import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// What the user told Lynk Key about their writing (D46).
public struct Personal: Sendable {
    /// A description or a sample.
    let voice: String
    public let ownWords: [String]
    /// In chats.
    public let name: String

    public init(voice: String = "", ownWords: [String] = [], name: String = "") {
        self.voice = voice.trimmingCharacters(in: .whitespacesAndNewlines)
        self.ownWords = ownWords
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func prompt(for action: RefineAction) -> String {
        var lines: [String] = []
        switch action {
        case .clarify, .shorten, .expand, .natural,
            .compose, .ask,
            .reply where !voice.isEmpty:
            lines.append(
                "Write the way this person does. Their own words about it, or a sample, for style only: \(quoted(voice))"
            )
        default: break
        }
        if !ownWords.isEmpty, action.replaces {
            lines.append("These are right as they are: \(quoted(ownWords.joined(separator: ", ")))")
        }
        return lines.map { $0 + "\n" }.joined()
    }

    private func quoted(_ text: String) -> String {
        (try? JSONEncoder().encode(text)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    /// `answer` without the corrections of the user's own words.
    public func keepingOwnWords(of original: String, in answer: String) -> String {
        guard !ownWords.isEmpty else { return answer }
        let own = Set(ownWords.flatMap { $0.lowercased().split(separator: " ").map(String.init) })
        return TextChanges(from: original, to: answer).text(refusing: { change in
            change.before.lowercased().split { !$0.isLetter && !$0.isNumber }
                .contains { own.contains(String($0)) }
        })
    }
}
