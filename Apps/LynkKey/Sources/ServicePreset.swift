import LynkKeyShared
import SwiftUI

/// The AI services that need only a key. Any other that answers like OpenAI is added by its address.
enum ServicePreset: String, CaseIterable, Identifiable {
    case deepseek, openAI, claude, gemini, openRouter

    var id: String { rawValue }

    var name: String {
        switch self {
        case .deepseek: "DeepSeek"
        case .openAI: "OpenAI"
        case .claude: "Claude"
        case .gemini: "Gemini"
        case .openRouter: "OpenRouter"
        }
    }

    var address: String {
        switch self {
        case .deepseek: "https://api.deepseek.com"
        case .openAI: "https://api.openai.com/v1"
        case .claude: "https://api.anthropic.com/v1"
        case .gemini: "https://generativelanguage.googleapis.com/v1beta/openai"
        case .openRouter: "https://openrouter.ai/api/v1"
        }
    }

    /// Small and fast ones, the best first: a sentence needs no more, and each pause asks.
    var models: [String] {
        switch self {
        case .deepseek: ["deepseek-flash"]
        case .openAI: ["gpt-6-luna", "gpt-5.6-luna", "gpt-5.4-mini"]
        case .claude: ["claude-haiku-5-5", "claude-haiku-4-5"]
        case .gemini: ["gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemini-3.6-flash"]
        case .openRouter: ["deepseek/deepseek-v4.1-flash", "deepseek/deepseek-v4-flash"]
        }
    }

    /// Where the user makes a key.
    var keyPage: URL {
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

    static func of(_ service: AIService) -> ServicePreset? {
        allCases.first { $0.address == service.address }
    }
}

/// The first letter of a service on a tile: the companies' own marks are not ours to use.
struct ServiceTile: View {
    let service: AIService
    var size: CGFloat = 26

    var body: some View {
        Text(verbatim: String(service.name.prefix(1)).uppercased())
            .font(.system(size: size * 0.5, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                tint.gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            )
            .accessibilityHidden(true)
    }

    private var tint: Color {
        switch ServicePreset.of(service) {
        case .deepseek: .blue
        case .openAI: .green
        case .claude: .orange
        case .gemini: .indigo
        case .openRouter: .purple
        case nil: .gray
        }
    }
}
