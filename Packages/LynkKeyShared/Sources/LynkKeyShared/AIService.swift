#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// An AI service the user added (D46). Its key is not here: only the refine helper keeps it, in the
/// Keychain (`AIServiceRequest`).
public struct AIService: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    /// The name shown.
    public var name: String
    /// Where its chat completions are, without the last part: "https://api.deepseek.com".
    public var address: String
    public var model: String

    public init(id: String = UUID().uuidString, name: String, address: String, model: String) {
        self.id = id
        self.name = name
        self.address = address
        self.model = model
    }

    /// `address` as a URL text may go to: https, or http on this Mac only.
    public var url: URL? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed),
            let host = url.host(), !host.isEmpty, url.user() == nil, url.query() == nil
        else { return nil }
        switch url.scheme {
        case "https": return url
        case "http": return ["localhost", "127.0.0.1", "[::1]", "::1"].contains(host) ? url : nil
        default: return nil
        }
    }
}

/// What the Settings window asks of the refine helper, which alone holds the keys and goes online:
/// it is run with `argument`, reads one request on stdin and prints one reply.
public enum AIServiceRequest: Codable, Equatable, Sendable {
    public static let argument = "--ai-service"

    /// Tries the service, with `key` or else the key kept, and keeps `key` when it works. An empty
    /// model takes the first of `preferring` that the service has.
    case save(AIService, key: String?, preferring: [String])
    /// The models the service offers, with `key` or else the key kept.
    case models(AIService, key: String?)
    /// Corrects a text the user tries in the window, with the settings in use.
    case correct(String)
    case remove(id: String)
}

public enum AIServiceReply: Codable, Equatable, Sendable {
    /// The service as it works, with its model.
    case saved(AIService)
    case models([String])
    case corrected(String, changes: Int)
    case removed
    case failed(RefineProblem)
}
