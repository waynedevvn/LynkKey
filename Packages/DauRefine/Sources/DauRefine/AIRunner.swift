import Foundation

public enum RefineError: Error, Equatable, Sendable {
    /// The chosen tool, or any tool when none is chosen, is not installed.
    case noTool
    case signedOut(AITool)
    case timedOut
    case cancelled
    case failed
}

/// Sends one request to a tool of the user's. Dấu writes the text to no file; the tool gets no
/// project settings and an empty folder, so text that holds instructions has little to act with.
public struct AIRunner: Sendable {
    private let finder: AIToolFinder
    private let timeout: Duration
    private let cleanup = Cleanup()

    public init(finder: AIToolFinder = .standard(), timeout: Duration = .seconds(60)) {
        self.finder = finder
        self.timeout = timeout
    }

    /// - Parameter chosen: the tool to use; nil takes the first one installed.
    public func run(
        _ action: RefineAction, _ input: RefineInput, with chosen: AITool? = nil,
        notesIn language: RefineLanguage
    ) async throws(RefineError) -> RefineAnswer {
        guard let (tool, url) = await finder.locate(chosen) else {
            throw Task.isCancelled ? .cancelled : .noTool
        }
        let files = FileManager.default
        let work = files.temporaryDirectory.appendingPathComponent("dau-\(UUID().uuidString)")
        let folder = work.appendingPathComponent("empty")
        defer { try? files.removeItem(at: work) }
        let output: ChildProcess.Output
        do {
            try files.createDirectory(
                at: folder, withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])
            let settings = work.appendingPathComponent("settings")
            let request = AIRequest(
                tool, system: RefinePrompt.system(action, notesIn: language),
                input: try RefinePrompt.user(input), settings: settings)
            if let text = request.settingsText { try Data(text.utf8).write(to: settings) }
            output = try await ChildProcess.run(
                url, request.arguments,
                environment: Self.environment(home: finder.home, tool: url),
                folder: folder, input: request.stdin, timeout: timeout)
        } catch ChildProcess.Failure.timedOut(let partial) {
            await forget(tool, url, partial)
            throw .timedOut
        } catch ChildProcess.Failure.cancelled(let partial) {
            await forget(tool, url, partial)
            throw .cancelled
        } catch {
            throw .failed
        }
        await forget(tool, url, output.out)
        if output.status == 0, let answer = AIRequest.answer(tool, output.out) { return answer }
        throw Self.asksToSignIn(output) ? .signedOut(tool) : .failed
    }

    /// Waits until the copies the tools saved are deleted. Call it before Dấu quits.
    public func finishCleanup() async { await cleanup.finish() }

    /// Starts deleting the conversation a tool saved, by its ID: with the tool's own command,
    /// then the transcript that command leaves.
    private func forget(_ tool: AITool, _ url: URL, _ out: Data) async {
        guard let id = AIRequest.savedConversation(tool, out) else { return }
        let home = finder.home
        await cleanup.add {
            _ = try? await ChildProcess.run(
                url, ["conversations", "clean", "--yes", id],
                environment: Self.environment(home: home, tool: url), folder: home, input: Data(),
                timeout: .seconds(10))
            try? FileManager.default.removeItem(at: AIRequest.transcript(of: id, home: home))
        }
    }

    /// Deletions still running. Tasks of their own, so cancelling a request does not cancel them.
    private actor Cleanup {
        private var running: [Task<Void, Never>] = []
        func add(_ body: @escaping @Sendable () async -> Void) {
            running.append(Task.detached(operation: body))
        }
        func finish() async {
            while let task = running.popLast() { await task.value }
        }
    }

    /// Only what the tools need: Dấu's own environment stays out. The tool's folder comes
    /// first, for a tool that runs the `node` installed beside it.
    static func environment(home: URL, tool: URL) -> [String: String] {
        let folders = [
            tool.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin",
            "/usr/bin", "/bin", "/usr/sbin", "/sbin",
        ]
        return [
            "HOME": home.path, "USER": NSUserName(), "LANG": "en_US.UTF-8",
            "PATH": folders.joined(separator: ":"), "TMPDIR": NSTemporaryDirectory(),
        ]
    }

    /// Read only once the answer is missing: Codex warns about signing in and still answers.
    private static func asksToSignIn(_ output: ChildProcess.Output) -> Bool {
        let text = String(decoding: output.out + output.err, as: UTF8.self).lowercased()
        return ["log in", "logged in", "/login", "sign in", "unauthorized", "api key"].contains {
            text.contains($0)
        }
    }
}
