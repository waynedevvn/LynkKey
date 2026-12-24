#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The AI services that need only a key. Any other that answers like OpenAI is added by its address.
public enum ServicePreset: String, CaseIterable, Identifiable, Sendable {
    case deepseek, openAI, claude, gemini, openRouter

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .deepseek: "DeepSeek"
        case .openAI: "OpenAI"
        case .claude: "Claude"
        case .gemini: "Gemini"
        case .openRouter: "OpenRouter"
        }
    }

    public var address: String {
        switch self {
        case .deepseek: "https://api.deepseek.com"
        case .openAI: "https://api.openai.com/v1"
        case .claude: "https://api.anthropic.com/v1"
        case .gemini: "https://generativelanguage.googleapis.com/v1beta/openai"
        case .openRouter: "https://openrouter.ai/api/v1"
        }
    }

    /// Small and fast ones, the best first: a sentence needs no more, and each pause asks.
    public var models: [String] {
        switch self {
        case .deepseek: ["deepseek-flash", "deepseek-v4-pro"]
        case .openAI: ["gpt-6-luna", "gpt-5.6-luna", "gpt-5.4-mini"]
        case .claude: ["claude-haiku-5-5", "claude-haiku-4-5"]
        case .gemini: ["gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemini-3.6-flash"]
        case .openRouter: ["deepseek/deepseek-v4.1-flash", "deepseek/deepseek-v4-flash"]
        }
    }

    /// Where the user makes a key.
    public var keyPage: URL {
        let page =
            switch self {
            case .deepseek: "https://platform.deepseek.com/api_keys"
            case .openAI: "https://platform.openai.com/api-keys"
            case .claude: "https://platform.claude.com/settings/keys"
            case .gemini: "https://aistudio.google.com/apikey"
            case .openRouter: "https://openrouter.ai/settings/keys"
            }
        return URL(string: page)!
    }

    public static func of(_ service: AIService) -> ServicePreset? {
        allCases.first { $0.address == service.address }
    }
}
