import Foundation

/// How one tool is started and how its output is read. It is started before the text is known, so
/// that it is ready when the user asks (`AIRunner.prepare`); the text goes in on stdin, never in an
/// argument, which `ps` shows. The flags were tried with Claude 2.1, Codex 0.177, Antigravity 1.6
/// and DeepSeek Harness 0.3.
///
/// A coding agent adds its instructions, the user's skills and rules, and every tool and MCP server
/// to each request. None of it helps with a sentence, it slows the answer, and a tool could carry
/// the text elsewhere, so all that can be left out is (`docs/superpowers/specs`, "Gửi kèm gì").
struct AIRequest {
    let arguments: [String]
    /// Files the tool reads, by their path in the private folder it runs in.
    var files: [String: String] = [:]

    static let instructions = "You help a person write."

    /// - Parameters:
    ///   - folder: the private folder the tool runs in.
    ///   - codexServers: the user's own MCP servers, to leave out one by one.
    init(_ tool: AITool, folder: URL, codexServers: [String] = []) {
        switch tool {
        case .claude:
            arguments = [
                "-p", "--model", "haiku", "--system-prompt", Self.instructions,
                "--tools", "", "--strict-mcp-config", "--setting-sources", "",
                "--no-session-persistence", "--disable-slash-commands",
                "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
            ]
        case .codex:
            let instructions = "instructions.txt"
            files[instructions] = Self.instructions
            let path = folder.appendingPathComponent(instructions).path
            let settings =
                Self.codexSettings + ["model_instructions_file=\"\(path)\""]
                + codexServers.map { "mcp_servers.\($0).enabled=false" }
            var list = [
                "exec", "--json", "--skip-git-repo-check", "--ephemeral", "-s", "read-only",
            ]
            for feature in Self.codexOff { list += ["--disable", feature] }
            for setting in settings { list += ["-c", setting] }
            arguments = list + ["-"]
        case .antigravity:
            // An agent of its own has no tools but those for MCP, which are denied; the list of
            // the user's skills stays.
            files[".agents/agents/lynkkey.md"] = """
                ---
                name: lynkkey
                description: \(Self.instructions)
                tools: []
                skills: []
                subagent: false
                mainAgent: true
                ---
                \(Self.instructions)
                """
            arguments = [
                "--agent", "lynkkey", "--model", "gemini-helium-low", "--sandbox",
                "--disable-slash-commands", "--log-file", "/dev/null", "--settings",
                #"{"permissions":{"allow":[],"ask":[],"deny":["command(*)","read_file(*)","write_file(*)","read_url(*)","execute_url(*)","mcp(*)"]}}"#,
                "--input-format", "stream-json", "--output-format", "stream-json",
            ]
        case .deepseek:
            // One process answers every request (`DeepSeekServer`).
            let settings = "settings.yml"
            files[settings] = Self.deepseekSettings
            arguments = [
                "--profile", "sdk", "--patch", folder.appendingPathComponent(settings).path,
            ]
        }
    }

    private static let codexOff = [
        "shell_tool", "plugins", "apps", "remote_plugin", "hooks", "goals", "multi_agent",
        "view_image", "tool_suggest", "image_generation", "browser_use", "computer_use",
        "in_app_browser", "skill_mcp_dependency_install",
    ]
    private static let codexSettings = [
        "model_reasoning_effort=\"low\"", "web_search=\"disabled\"", "project_doc_max_bytes=0",
        "skills.include_instructions=false", "skills.bundled.enabled=false",
        "include_permissions_instructions=false", "include_apps_instructions=false",
        "include_environment_context=false", "include_collaboration_mode_instructions=false",
    ]

    /// The names of the MCP servers in Codex's settings. Only the table headers are looked at: the
    /// tables may hold secrets. A name that needs quotes cannot be named in a `-c` and is left.
    static func codexServers(in settings: String) -> [String] {
        let found = settings.split(whereSeparator: \.isNewline).compactMap { line -> String? in
            let start = "[mcp_servers."
            guard line.hasPrefix(start) else { return nil }
            let name = line.dropFirst(start.count).prefix { $0 != "." && $0 != "]" }
            let isPlain = name.allSatisfy {
                $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")
            }
            return name.isEmpty || !isPlain ? nil : String(name)
        }
        return Set(found).sorted()
    }

    /// The request as the tool reads it on stdin.
    static func message(_ tool: AITool, system: String, input: String) -> Data {
        let text = "\(system)\nUse no tools.\nINPUT: \(input)"
        func line(_ value: some Encodable) -> Data {
            ((try? JSONEncoder().encode(value)) ?? Data()) + Data("\n".utf8)
        }
        switch tool {
        case .claude: return line(ClaudeEvent(message: .init(content: text)))
        case .antigravity: return line(AntigravityEvent(message: .init(content: text)))
        case .codex, .deepseek: return Data(text.utf8)
        }
    }

    /// A profile patch for Lynk Key's own process, above every other layer. On: the sign-in, always
    /// for DeepSeek's own server: the app can be set to another provider, key or model, which must
    /// not change where the text goes. Off: saving sessions, logs sent to DeepSeek, every tool, and
    /// the parts for coding work, which hold a quarter of the memory.
    static let deepseekSettings: String = {
        let on = ["credentials", "authorization", "deepseek-account"]
        let official = ["llm-deepseek", "llm-deepseek-account"]
        let off = [
            "session-persistence-jsonl", "session-projection-cache", "session-log-deepseek",
            "session-telemetry-otel", "otel", "session-title-llm", "agent-instructions",
            "tool-bash", "tool-jobs", "tool-fs", "tool-fs-search", "tool-skill", "tool-agent-team",
            "tool-subagent-control", "tool-subagent", "tool-subagent-fork", "tool-workflow",
            "tool-todo", "tool-goal", "tool-web",
            "web", "web-search-deepseek", "web-deepseek-api", "web-fetch-http",
            "office-kit", "tool-document", "workspace-dependencies", "skill-office", "present",
            "file-upload", "deliverable-file-references", "file-reference-local", "action-cards",
            "creation-recommendations", "plugin-recommendations", "command-feedback", "schedule",
            "time-context", "tool-schedule", "tool-plugin-manager", "plugin-manager",
            "config-editor", "mcp-manager", "mcp-resources", "tool-cordis", "cordis-host-runner",
            "subagent", "agent-team", "subagent-spawn-in-process", "subagent-fork-in-process",
            "ptc-runtime", "workflow-ptc", "goal", "goal-round-driver", "command-goal",
            "plan-mode", "jobs", "compaction-basic", "command-compact", "image-offload",
            "tool-result-pruner", "repeat-tool-reminder", "spill-local", "spill-policy", "skill",
            "skill-filesystem", "upstream-skills", "plugin-package-inventory-deepseek",
            "llm-pi-ai",
        ]
        return on.map { "- id: \($0)\n  disabled: false\n" }.joined()
            + official.map {
                "- id: \($0)\n  config:\n    baseURL: https://api.deepseek.com/anthropic\n"
            }.joined()
            + off.map { "- id: \($0)\n  disabled: true\n" }.joined()
    }()

    private struct Content: Encodable {
        var role = "user"
        var content: String
    }
    private struct ClaudeEvent: Encodable {
        var type = "user"
        var message: Content
    }
    private struct AntigravityEvent: Encodable {
        var event = "user"
        var message: Content
    }

    private struct CodexEvent: Decodable {
        struct Item: Decodable {
            var type: String
            var text: String?
        }
        var item: Item
    }

    /// A line of either stream; Claude's `result` is the reply, Antigravity's holds it.
    private struct Line: Decodable {
        enum Result: Decodable {
            case reply(String)
            case object(response: String?)
            private struct Object: Decodable { var response: String? }
            init(from decoder: any Decoder) throws {
                let value = try decoder.singleValueContainer()
                if let text = try? value.decode(String.self) {
                    self = .reply(text)
                } else {
                    self = .object(response: try value.decode(Object.self).response)
                }
            }
        }
        var conversation: String?
        var isError: Bool?
        var result: Result?
        enum CodingKeys: String, CodingKey {
            case conversation = "conversation_id"
            case isError = "is_error"
            case result
        }
    }

    /// Whether `out` already holds the answer. Claude takes about a second more to end, Codex two.
    /// Antigravity must end first: only then is its saved conversation there to delete.
    static func isDone(_ tool: AITool, _ out: Data) -> Bool {
        (tool == .claude || tool == .codex) && out.last == UInt8(ascii: "\n")
            && reply(tool, out) != nil
    }

    /// What the tool said; nil when it said nothing.
    static func reply(_ tool: AITool, _ out: Data) -> String? {
        let text: String? =
            switch tool {
            case .deepseek: nil
            case .codex:
                lines(out).lazy.reversed().compactMap { decode(CodexEvent.self, $0)?.item }
                    .first { $0.type == "agent_message" }?.text
            case .claude, .antigravity: result(in: out)
            }
        guard let text, text.contains(where: { !$0.isWhitespace }) else { return nil }
        return text
    }

    private static func result(in out: Data) -> String? {
        let last = lines(out).compactMap { decode(Line.self, $0) }.last { $0.result != nil }
        guard let last, last.isError != true else { return nil }
        switch last.result {
        case .reply(let text)?: return text
        case .object(let text)?: return text
        case nil: return nil
        }
    }

    /// Where Antigravity keeps the transcript of conversation `id`; its own "clean" command
    /// drops the conversation and leaves this folder (1.6.2).
    static func transcript(of id: String, home: URL) -> URL {
        home.appendingPathComponent(".gemini/antigravity-cli/brain/\(id)")
    }

    /// The conversation Antigravity saved with the text in it, named in its first line, so it is
    /// known for a request that was cut short too. Anything but a UUID is not used.
    static func savedConversation(_ tool: AITool, _ out: Data) -> String? {
        guard tool == .antigravity else { return nil }
        return lines(out).lazy.compactMap { decode(Line.self, $0)?.conversation }
            .first { UUID(uuidString: $0) != nil }
    }

    private static func lines(_ out: Data) -> [Data] {
        out.split(separator: UInt8(ascii: "\n")).map { Data($0) }
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        try? JSONDecoder().decode(type, from: data)
    }
}
