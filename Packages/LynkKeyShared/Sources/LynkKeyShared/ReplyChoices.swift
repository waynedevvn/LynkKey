import Foundation

/// Answers to choose from, for the conversation on the screen (D48).
public struct ReplyChoices: Equatable, Sendable {
    /// Who is answered; nil when that is not clear.
    public var name: String?
    public var replies: [String]

    private static let most = 3

    /// What `init` reads.
    public var text: String {
        (["to: \(name ?? "-")"] + replies.map { "- \($0)" }).joined(separator: "\n")
    }

    /// Reads lines `to: name` and `- answer`; nil when there is no answer among them.
    public init?(_ text: String) {
        replies = []
        for line in text.split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: .whitespaces)
            if line.lowercased().hasPrefix("to:") {
                let name = line.dropFirst(3).trimmingCharacters(in: .whitespaces)
                let isName = name.contains(where: \.isLetter) && !["them", "me"].contains(name)
                self.name = isName ? name : nil
            } else if line.hasPrefix("- ") {
                let reply = line.dropFirst(2).trimmingCharacters(
                    in: .whitespaces.union(CharacterSet(charactersIn: "\"“”")))
                if !reply.isEmpty, !replies.contains(reply) { replies.append(reply) }
            }
        }
        guard !replies.isEmpty else { return nil }
        replies = Array(replies.prefix(Self.most))
    }
}
