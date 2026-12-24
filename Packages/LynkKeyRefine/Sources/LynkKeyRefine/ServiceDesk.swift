import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Answers what the Settings window asks about the AI services (`AIServiceRequest`).
public struct ServiceDesk: Sendable {
    private let client: AIClient
    private let keys: any KeyStoring

    public init(client: AIClient = AIClient(timeout: .seconds(20)), keys: any KeyStoring) {
        self.client = client
        self.keys = keys
    }

    public func answer(_ request: AIServiceRequest) async -> AIServiceReply {
        switch request {
        case .remove(let id):
            keys.remove(id)
            return .removed
        case .correct: return .failed(.failed)
        case .models(let service, let new):
            guard let key = Self.typed(new) ?? keys.key(for: service) else {
                return .failed(.wrongKey(service.name))
            }
            do throws(RefineError) {
                return .models(Self.writing(try await client.models(service, key: key)))
            } catch {
                return .failed(error.problem(service.name))
            }
        case .save(let service, let new, let preferring):
            return await save(service, new, preferring)
        }
    }

    private func save(
        _ service: AIService, _ new: String?, _ preferring: [String]
    ) async -> AIServiceReply {
        guard service.url != nil else { return .failed(.failed) }
        guard let key = Self.typed(new) ?? keys.key(for: service) else {
            return .failed(.wrongKey(service.name))
        }
        var service = service
        do throws(RefineError) {
            if service.model.isEmpty {
                let models = Self.writing(try await client.models(service, key: key))
                guard let model = Self.model(preferring, of: models) else { throw .failed }
                service.model = model
            }
            // Some services list their models for any key, and a list says nothing of the credit.
            _ = try await client.ask("Reply with OK.", service, key: key)
        } catch {
            return .failed(error.problem(service.name))
        }
        guard keys.keep(key, for: service) else { return .failed(.failed) }
        return .saved(service)
    }

    private static func typed(_ key: String?) -> String? {
        let key = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return key.isEmpty ? nil : key
    }

    /// The first of `preferring` the service has, else its first; Gemini puts "models/" before.
    static func model(_ preferring: [String], of models: [String]) -> String? {
        for name in preferring {
            if let found = models.first(where: { $0 == name || $0 == "models/" + name }) {
                return found
            }
        }
        return models.isEmpty ? preferring.first : models.first
    }

    /// Without the models that do not write text.
    static func writing(_ models: [String]) -> [String] {
        let others = [
            "embed", "tts", "whisper", "image", "imagen", "veo", "audio", "realtime", "moderation",
            "transcribe", "rerank", "dall-e", "sora", "live", "aqa", "robotics",
        ]
        return models.filter { name in !others.contains { name.lowercased().contains($0) } }
    }
}

extension RefineError {
    /// What to tell the user about the service called `name`.
    public func problem(_ name: String) -> RefineProblem {
        switch self {
        case .noService: .noService
        case .wrongKey: .wrongKey(name)
        case .noCredit: .noCredit(name)
        case .offline: .offline
        case .timedOut, .cancelled, .failed: .failed
        }
    }
}
