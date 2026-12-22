import Foundation

/// How one tool is started and how its output is read. It is started before the text is known, so
/// that it is ready when the user asks (`AIRunner.prepare`); the text goes in on stdin, never in an
/// argument, which `ps` shows. The flags were tried with Claude 2.1, Codex 0.177, Antigravity 1.6
/// and DeepSeek Harness 0.3.
struct AIRequest {
    let arguments: [String]
    /// What the tool reads from `settings`; nil when it needs no file.
    let settingsText: String?

    init(_ tool: AITool, settings: URL) {
        switch tool {
        case .claude:
            arguments = [
                "-p", "--model", "haiku", "--system-prompt", "You help a person write.",
                "--tools", "", "--strict-mcp-config", "--setting-sources", "",
                "--no-session-persistence", "--disable-slash-commands",
                "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
            ]
        case .codex:
            arguments = [
                "exec", "--skip-git-repo-check", "--ephemeral", "-s", "read-only",
                "--disable", "shell_tool", "-c", "model_reasoning_effort=\"low\"", "-",
            ]
        case .antigravity:
            // Its tools cannot be left out, only denied.
            arguments = [
                "--model", "gemini-helium-low", "--sandbox", "--disable-slash-commands",
                "--log-file", "/dev/null", "--settings",
                #"{"permissions":{"allow":[],"ask":[],"deny":["command(*)","read_file(*)","write_file(*)","read_url(*)","execute_url(*)","mcp(*)"]}}"#,
                "--input-format", "stream-json", "--output-format", "stream-json",
            ]
        case .deepseek:
            arguments = [
                "--profile", "headless", "--patch", settings.path, "--approval-policy", "never",
                "-",
            ]
        }
        settingsText = tool == .deepseek ? Self.deepseekSettings : nil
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

    /// A profile patch for this run only. On: the sign-in of the DeepSeek app, which headless mode
    /// leaves out unless asked (its README, "Credentials"). Off: saving the session, logs sent
    /// to DeepSeek, every tool, and reasoning, which triples the time.
    static let deepseekSettings: String = {
        let on = ["credentials", "authorization", "deepseek-account"]
        let off = [
            "session-persistence-jsonl", "session-projection-cache", "session-log-deepseek",
            "session-telemetry-otel", "otel", "session-title-llm", "agent-instructions",
            "tool-bash", "tool-jobs", "tool-fs", "tool-fs-search", "tool-skill", "tool-agent-team",
            "tool-subagent-control", "tool-subagent", "tool-subagent-fork", "tool-workflow",
            "tool-todo", "tool-goal", "tool-web",
        ]
        return on.map { "- id: \($0)\n  disabled: false\n" }.joined()
            + off.map { "- id: \($0)\n  disabled: true\n" }.joined()
            + "- id: agent-default-model\n  config:\n    provider: deepseek-official\n    model: deepseek-flash\n    reasoningEffort: \"off\"\n"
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

    /// Whether `out` already holds the answer. Claude takes about a second more to end.
    /// Antigravity must end first: only then is its saved conversation there to delete.
    static func isDone(_ tool: AITool, _ out: Data) -> Bool {
        tool == .claude && out.last == UInt8(ascii: "\n") && answer(tool, out) != nil
    }

    static func answer(_ tool: AITool, _ out: Data) -> RefineAnswer? {
        switch tool {
        case .codex, .deepseek:
            return RefineAnswer(parsing: String(decoding: out, as: UTF8.self))
        case .claude, .antigravity:
            guard
                let last = lines(out).compactMap({ decode(Line.self, $0) }).last(where: {
                    $0.result != nil
                }),
                last.isError != true
            else { return nil }
            switch last.result {
            case .reply(let text)?, .object(let text?)?: return RefineAnswer(parsing: text)
            case .object(nil)?, nil: return nil
            }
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
