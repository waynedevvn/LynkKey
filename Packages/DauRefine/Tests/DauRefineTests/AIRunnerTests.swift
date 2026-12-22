import Foundation
import Testing

@testable import DauRefine

/// Fake `claude` and `codex` scripts in a temporary home folder.
private final class FakeHome: Sendable {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(
        "dau-refine-\(UUID().uuidString)")
    init() throws {
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: url) }
    var bin: URL { url.appendingPathComponent(".local/bin") }
    func file(_ name: String) -> URL { url.appendingPathComponent(name) }

    /// One script for every fake tool, reading its body from a file beside the link that ran it:
    /// macOS checks each new script at its first run, for 0.4 s or more.
    private static let shared: URL = {
        let script = FileManager.default.temporaryDirectory.appendingPathComponent(
            "dau-refine-tool-\(getpid())")
        try! Data("#!/bin/sh\n[ -e \"$0.body\" ] && . \"$0.body\"\n".utf8).write(to: script)
        try! FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: script.path)
        let first = try! Process.run(script, arguments: [])
        first.waitUntilExit()
        return script
    }()

    @discardableResult
    func tool(_ name: String, _ body: String, in folder: URL? = nil) throws -> URL {
        let link = (folder ?? bin).appendingPathComponent(name)
        try Data("H='\(url.path)'\n\(body)\n".utf8).write(to: link.appendingPathExtension("body"))
        try? FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: Self.shared)
        return link
    }
    func read(_ name: String) throws -> String {
        try String(contentsOf: file(name), encoding: .utf8)
    }
    var finder: AIToolFinder { AIToolFinder(home: url, folders: [bin], loginShell: nil) }
}

private let input = RefineInput(app: "Mail", before: "", selection: "teh secret", after: "")
private let answer = #"{"text":"the secret","note":"","reasons":[]}"#

@Suite("Running the AI tools", .serialized)
struct AIRunnerTests {
    private func run(
        _ home: FakeHome, with tool: AITool? = nil, timeout: Duration = .seconds(10)
    ) async -> Result<
        RefineAnswer, RefineError
    > {
        let runner = AIRunner(finder: home.finder, timeout: timeout)
        do throws(RefineError) {
            return .success(try await runner.run(.correct, input, with: tool, notesIn: .english))
        } catch {
            return .failure(error)
        }
    }

    @Test("Claude: structured output, text on stdin only, bare environment, empty folder")
    func claude() async throws {
        let home = try FakeHome()
        try home.tool(
            "claude",
            """
            printf '%s\\n' "$@" > "$H/args"; cat > "$H/stdin"; env | cut -d= -f1 | sort > "$H/env"
            pwd > "$H/pwd"; ls -A > "$H/ls"
            echo '{"is_error":false,"result":"","structured_output":\(answer)}'
            """)
        #expect(await run(home) == .success(RefineAnswer(text: "the secret")))
        let args = try home.read("args")
        for flag in [
            "-p", "--tools", "--strict-mcp-config", "--setting-sources", "--json-schema",
            "--no-session-persistence", "--disable-slash-commands",
        ] {
            #expect(args.contains(flag + "\n"))
        }
        #expect(!args.contains("secret"))
        #expect(try home.read("stdin").contains("teh secret"))
        let allowed: Set = [
            "HOME", "USER", "PATH", "TMPDIR", "LANG", "PWD", "SHLVL", "_", "OLDPWD",
            "__CF_USER_TEXT_ENCODING",
        ]
        let names = try home.read("env").split(separator: "\n").map(String.init)
        #expect(Set(names).subtracting(allowed).isEmpty)
        #expect(try home.read("ls").isEmpty)
        let folder = try home.read("pwd").trimmingCharacters(in: .newlines)
        #expect(!FileManager.default.fileExists(atPath: folder))
    }

    @Test("Codex: only without Claude, answer on stdout, read-only and without a shell")
    func codex() async throws {
        let home = try FakeHome()
        try home.tool(
            "codex", "printf '%s\\n' \"$@\" > \"$H/args\"; cat > \"$H/stdin\"; echo '\(answer)'")
        #expect(await run(home) == .success(RefineAnswer(text: "the secret")))
        let args = try home.read("args")
        for flag in ["exec", "--ephemeral", "read-only", "shell_tool", "--output-schema"] {
            #expect(args.contains(flag + "\n"))
        }
        #expect(!args.contains("secret"))
        try home.tool("claude", "cat > /dev/null; echo '{\"structured_output\":\(answer)}'")
        try FileManager.default.removeItem(at: home.file("args"))
        #expect(await run(home) == .success(RefineAnswer(text: "the secret")))
        #expect(!FileManager.default.fileExists(atPath: home.file("args").path))
        #expect(await run(home, with: .codex) == .success(RefineAnswer(text: "the secret")))
        #expect(FileManager.default.fileExists(atPath: home.file("args").path))
    }

    @Test("no tool on the Mac")
    func none() async throws {
        #expect(await run(try FakeHome()) == .failure(.noTool))
    }

    @Test(
        "answers that are not answers",
        arguments: [
            ("cat >/dev/null; echo hello", RefineError.failed),
            ("cat >/dev/null; exit 3", .failed),
            ("exit 0", .failed),
            (
                "cat >/dev/null; echo '{\"is_error\":true,\"result\":\"Not logged in · Please run /login\"}'; exit 1",
                .signedOut(.claude)
            ),
            ("cat >/dev/null; echo 'Please log in first' >&2; exit 1", .signedOut(.claude)),
        ])
    func bad(body: String, error: RefineError) async throws {
        let home = try FakeHome()
        try home.tool("claude", body)
        #expect(await run(home) == .failure(error))
    }

    @Test("a warning about signing in does not spoil a good answer")
    func warning() async throws {
        let home = try FakeHome()
        try home.tool(
            "claude",
            "cat >/dev/null; echo 'log in again' >&2; echo '{\"structured_output\":\(answer)}'")
        #expect(await run(home) == .success(RefineAnswer(text: "the secret")))
    }

    @Test("much text on both pipes does not block")
    func pipes() async throws {
        let home = try FakeHome()
        try home.tool(
            "claude",
            "head -c 1000000 /dev/zero | tr '\\0' x >&2; cat >/dev/null; echo '{\"structured_output\":\(answer)}'"
        )
        #expect(await run(home) == .success(RefineAnswer(text: "the secret")))
    }

    /// Whether the process whose ID the script wrote to `name` is gone within two seconds.
    private func isGone(_ name: String, in home: FakeHome) async throws -> Bool {
        let pid = try #require(
            pid_t(try home.read(name).trimmingCharacters(in: .whitespacesAndNewlines)))
        for _ in 0..<40 {
            if kill(pid, 0) != 0 { return true }
            try await Task.sleep(for: .milliseconds(50))
        }
        return false
    }

    @Test("a tool that hangs is ended with its children")
    func timeout() async throws {
        let home = try FakeHome()
        try home.tool("claude", "trap '' TERM; sleep 60 & echo $! > \"$H/child\"; wait; sleep 60")
        let clock = ContinuousClock()
        let time = await clock.measure {
            #expect(await run(home, timeout: .seconds(1)) == .failure(.timedOut))
        }
        #expect(time < .seconds(3))
        #expect(try await isGone("child", in: home))
    }

    @Test("cancelling the request ends the tool")
    func cancel() async throws {
        let home = try FakeHome()
        try home.tool("claude", "echo $$ > \"$H/pid\"; sleep 60")
        let task = Task { await run(home) }
        while !FileManager.default.fileExists(atPath: home.file("pid").path) {
            try await Task.sleep(for: .milliseconds(20))
        }
        task.cancel()
        #expect(await task.value == .failure(.cancelled))
        #expect(try await isGone("pid", in: home))
    }

    /// A fake `agy`: saves the request twice like the real one, whose `conversations clean`
    /// deletes one of the two.
    private static let conversation = "0f6f107f-c720-4c9a-8e12-7d4b1f9a2c08"
    private static let brain = ".gemini/antigravity-cli/brain"

    private func expectForgotten(in home: FakeHome) {
        for name in ["saved-\(Self.conversation)", "\(Self.brain)/\(Self.conversation)"] {
            #expect(!FileManager.default.fileExists(atPath: home.file(name).path))
        }
        #expect(FileManager.default.fileExists(atPath: home.file("\(Self.brain)/other").path))
    }

    private static func antigravity(then rest: String) -> String {
        """
        if [ "$1" = conversations ]; then
          [ "$2 $3" = "clean --yes" ] && rm "$H/saved-$4"; exit
        fi
        printf '%s\\n' "$@" > "$H/args"
        head -n 1 > "$H/saved-\(conversation)"
        mkdir -p "$HOME/\(brain)/\(conversation)" "$HOME/\(brain)/other"
        cp "$H/saved-\(conversation)" "$HOME/\(brain)/\(conversation)/transcript.jsonl"
        echo '{"event":"init","conversation_id":"\(conversation)","init":{}}'
        \(rest)
        """
    }

    @Test("Antigravity: text on stdin only, tools denied, and the copy it saves is deleted")
    func antigravity() async throws {
        let home = try FakeHome()
        try home.tool(
            "agy",
            Self.antigravity(
                then:
                    "cp \"$H/saved-\(Self.conversation)\" \"$H/stdin\"; echo '{\"event\":\"result\",\"result\":{\"structured_output\":\(answer)}}'"
            ))
        let runner = AIRunner(finder: home.finder)
        let result = try await runner.run(.correct, input, notesIn: .english)
        #expect(result == RefineAnswer(text: "the secret"))
        #expect(try home.read("stdin").contains("teh secret"))
        let args = try home.read("args")
        #expect(!args.contains("secret"))
        #expect(args.contains("\"read_file(*)\""))
        await runner.finishCleanup()
        expectForgotten(in: home)
    }

    @Test("Antigravity: the saved copy is deleted when the request is cut short too")
    func antigravityCutShort() async throws {
        let home = try FakeHome()
        try home.tool("agy", Self.antigravity(then: "sleep 60"))
        let runner = AIRunner(finder: home.finder, timeout: .seconds(1))
        await #expect(throws: RefineError.timedOut) {
            try await runner.run(.correct, input, notesIn: .english)
        }
        #expect(FileManager.default.fileExists(atPath: home.file("args").path))
        await runner.finishCleanup()
        expectForgotten(in: home)
    }

    @Test("DeepSeek: the object is found inside a sentence or a code block")
    func deepseek() async throws {
        let home = try FakeHome()
        try home.tool(
            "dsh",
            "while [ \"$1\" != --patch ]; do shift; done; cp \"$2\" \"$H/patch\"; echo x > \"$H/args\"; cat > \"$H/stdin\"; echo 'Here:'; echo '```json'; echo '\(answer)'; echo '```'"
        )
        #expect(await run(home, with: .deepseek) == .success(RefineAnswer(text: "the secret")))
        let patch = try home.read("patch")
        #expect(!patch.contains("secret"))
        #expect(patch.contains("- id: session-persistence-jsonl\n  disabled: true"))
        #expect(patch.contains("- id: tool-bash\n  disabled: true"))
        #expect(patch.contains("- id: credentials\n  disabled: false"))
        #expect(try home.read("stdin").contains("teh secret"))
    }

    @Test("a chosen tool that is gone is not replaced by another one")
    func chosenGone() async throws {
        let home = try FakeHome()
        try home.tool("claude", "cat >/dev/null; echo '{\"structured_output\":\(answer)}'")
        #expect(await run(home, with: .codex) == .failure(.noTool))
    }

    @Test("the list holds every installed tool, those only the login shell knows too")
    func installed() async throws {
        let home = try FakeHome()
        let elsewhere = home.file("elsewhere")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        let dsh = try home.tool("dsh", "", in: elsewhere)
        try home.tool("codex", "")
        try home.tool("agy", "")
        let shell = try home.tool("shell", "echo Welcome; echo /nowhere/claude; echo '\(dsh.path)'")
        let finder = AIToolFinder(home: home.url, folders: [home.bin], loginShell: shell)
        #expect(await finder.installed() == [.deepseek, .antigravity, .codex])
        #expect(await finder.locate(.deepseek)?.1.path == dsh.path)
        #expect(await finder.locate(nil)?.0 == .deepseek)
    }

    @Test("a login shell that hangs is not waited for, and is ended")
    func stuckShell() async throws {
        let home = try FakeHome()
        let stuck = try home.tool("stuck", "echo $$ > \"$H/shell\"; trap '' TERM; sleep 60")
        let clock = ContinuousClock()
        let time = await clock.measure {
            #expect(
                await AIToolFinder(home: home.url, folders: [], loginShell: stuck).installed() == []
            )
        }
        #expect(time < .seconds(5))
        #expect(try await isGone("shell", in: home))
    }
}
