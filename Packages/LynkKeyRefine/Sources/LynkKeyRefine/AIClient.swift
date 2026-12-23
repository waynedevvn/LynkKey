import Foundation
import LynkKeyShared

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

public enum RefineError: Error, Equatable, Sendable {
    case noService
    case wrongKey
    case noCredit
    case offline
    case timedOut
    case cancelled
    case failed
}

/// Talks to an AI service: the chat completions of OpenAI, which DeepSeek, Claude, Gemini,
/// OpenRouter and most others answer too. Keeps no cookie, cache or other trace on the Mac.
public struct AIClient: Sendable {
    private let session: URLSession
    private let effort = Effort()

    public init(timeout: Duration = .seconds(60)) {
        self.init(timeout: timeout, protocols: nil)
    }

    /// - Parameter protocols: answer in place of the network, in tests.
    init(timeout: Duration = .seconds(60), protocols: [AnyClass]?) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Double(timeout.components.seconds)
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        if let protocols { configuration.protocolClasses = protocols }
        session = URLSession(
            configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
    }

    /// The service's answer to `message`.
    func ask(
        _ message: String, _ service: AIService, key: String
    ) async throws(RefineError) -> String {
        while true {
            let level = await effort.level(for: service)
            let body = Body(
                model: service.model,
                messages: [
                    .init(role: "system", content: "You help a person write."),
                    .init(role: "user", content: message),
                ], effort: level)
            let (data, status) = try await send(
                "chat/completions", service, key: key, body: try? JSONEncoder().encode(body))
            // Which words a model takes for "do not reason first" differs: the next ones are tried,
            // and kept for the requests to come.
            if status == 400 || status == 422, level != nil, Self.isAboutEffort(data) {
                await effort.lower(than: level, for: service)
                continue
            }
            try Self.check(status, data)
            let answer = try? JSONDecoder().decode(Answer.self, from: data)
            guard let text = answer?.choices.first?.message.content,
                text.contains(where: { !$0.isWhitespace })
            else { throw .failed }
            return text
        }
    }

    /// The names of the models the service offers; empty when it does not tell.
    func models(_ service: AIService, key: String) async throws(RefineError) -> [String] {
        let (data, status) = try await send("models", service, key: key, body: nil)
        if status == 404 || status == 405 { return [] }
        try Self.check(status, data)
        return ((try? JSONDecoder().decode(Models.self, from: data))?.data ?? []).map(\.id)
    }

    /// Opens the connection, so that the next request does not wait for it.
    func connect(_ service: AIService, key: String) async {
        _ = try? await send("models", service, key: key, body: nil)
    }

    private func send(
        _ path: String, _ service: AIService, key: String, body: Data?
    ) async throws(RefineError) -> (Data, Int) {
        guard let url = service.url?.appending(path: path) else { throw .failed }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw .cancelled
            case .timedOut: throw .timedOut
            case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost,
                .networkConnectionLost, .dnsLookupFailed:
                throw .offline
            default: throw .failed
            }
        } catch {
            throw Task.isCancelled ? .cancelled : .failed
        }
    }

    private static func check(_ status: Int, _ data: Data) throws(RefineError) {
        guard !(200..<300).contains(status) else { return }
        let words = String(decoding: data, as: UTF8.self).lowercased()
        switch status {
        case 401, 403: throw .wrongKey
        case 402: throw .noCredit
        // Gemini and OpenAI say these with other codes.
        case 400 where words.contains("api key"): throw .wrongKey
        case 400 where words.contains("credit balance"), 429 where words.contains("quota"):
            throw .noCredit
        default: throw .failed
        }
    }

    private static func isAboutEffort(_ data: Data) -> Bool {
        let words = String(decoding: data, as: UTF8.self).lowercased()
        return ["reasoning", "effort", "thinking"].contains { words.contains($0) }
    }

    /// How little each model can be told to reason.
    private actor Effort {
        private static let levels: [String?] = ["none", "minimal", "low", nil]
        private var known: [String: Int] = [:]

        private func name(_ service: AIService) -> String { service.address + "\n" + service.model }
        func level(for service: AIService) -> String? { Self.levels[known[name(service)] ?? 0] }
        func lower(than level: String?, for service: AIService) {
            guard let index = Self.levels.firstIndex(of: level), index + 1 < Self.levels.count
            else { return }
            known[name(service)] = index + 1
        }
    }

    /// A redirect could take the text and the key to another server.
    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
        ) async -> URLRequest? { nil }
    }

    // MARK: - Messages

    private struct Body: Encodable {
        struct Message: Encodable {
            var role: String
            var content: String
        }
        var model: String
        var messages: [Message]
        var effort: String?
        enum CodingKeys: String, CodingKey {
            case model, messages
            case effort = "reasoning_effort"
        }
    }
    private struct Answer: Decodable {
        struct Choice: Decodable { var message: Message }
        struct Message: Decodable { var content: String? }
        var choices: [Choice]
    }
    private struct Models: Decodable {
        struct Model: Decodable { var id: String }
        var data: [Model]
    }
}
