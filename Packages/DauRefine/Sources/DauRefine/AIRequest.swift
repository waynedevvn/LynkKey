import Foundation

/// How one tool is asked and how its output is read. The text goes in on stdin, never in an
/// argument, which `ps` shows. The flags were tried with Claude 2.1, Codex 0.177 and Antigravity
/// 1.6; DeepSeek's follow its documentation (`dsh` headless) and were not tried.
struct AIRequest {
    let arguments: [String]
    let stdin: Data

    init(_ tool: AITool, system: String, input: String, schema: URL) {
        switch tool {
        case .claude:
            arguments = [
                "-p", "--model", "haiku", "--system-prompt", system, "--tools", "",
                "--strict-mcp-config", "--setting-sources", "", "--no-session-persistence",
                "--disable-slash-commands", "--json-schema", RefinePrompt.schema,
                "--output-format", "json",
            ]
            stdin = Data(input.utf8)
        case .codex:
            arguments = [
                "exec", "--skip-git-repo-check", "--ephemeral", "-s", "read-only",
                "--disable", "shell_tool", "-c", "model_reasoning_effort=\"low\"",
                "--output-schema", schema.path, system,
            ]
            stdin = Data(input.utf8)
        case .antigravity:
            // Its tools cannot be left out, only denied.
            arguments = [
                "--model", "gemini-helium-low", "--sandbox", "--disable-slash-commands",
                "--log-file", "/dev/null", "--settings",
                #"{"permissions":{"allow":[],"ask":[],"deny":["command(*)","read_file(*)","write_file(*)","read_url(*)","execute_url(*)","mcp(*)"]}}"#,
                "--json-schema", RefinePrompt.schema,
                "--input-format", "stream-json", "--output-format", "stream-json",
            ]
            let event = Event(message: .init(content: "\(system)\nUse no tools.\nINPUT: \(input)"))
            stdin = ((try? JSONEncoder().encode(event)) ?? Data()) + Data("\n".utf8)
        case .deepseek:
            arguments = ["--profile", "headless", "--approval-policy", "never", "-"]
            stdin = Data(
                """
                \(system)
                Use no tools. Reply with one JSON object and nothing else, matching this schema:
                \(RefinePrompt.schema)
                INPUT: \(input)
                """.utf8)
        }
    }

    private struct Event: Encodable {
        struct Message: Encodable { var content: String }
        var event = "user"
        var message: Message
    }

    private struct Structured: Decodable {
        var answer: RefineAnswer?
        enum CodingKeys: String, CodingKey { case answer = "structured_output" }
    }
    private struct Line: Decodable {
        var conversation: String?
        var result: Structured?
        enum CodingKeys: String, CodingKey {
            case conversation = "conversation_id"
            case result
        }
    }

    static func answer(_ tool: AITool, _ out: Data) -> RefineAnswer? {
        switch tool {
        case .claude:
            return decode(Structured.self, out)?.answer
        case .codex:
            return decode(RefineAnswer.self, out)
        case .antigravity:
            return lines(out).compactMap { decode(Line.self, $0)?.result?.answer }.last
        case .deepseek:
            // No schema flag: the object may come in a sentence or a code block.
            guard let start = out.firstIndex(of: UInt8(ascii: "{")),
                let end = out.lastIndex(of: UInt8(ascii: "}")), start < end
            else { return nil }
            return decode(RefineAnswer.self, Data(out[start...end]))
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
