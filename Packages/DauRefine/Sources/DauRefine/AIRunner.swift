import DauShared
import Foundation
import os

public enum RefineError: Error, Equatable, Sendable {
    /// The chosen tool, or any tool when none is chosen, is not installed.
    case noTool
    case signedOut(AITool)
    case timedOut
    case cancelled
    case failed
}

/// Sends one request to a tool of the user's. Dấu writes the text to no file; the tool gets no
/// project settings and a folder with nothing of the user's, so text that holds instructions has little to act with.
public struct AIRunner: Sendable {
    private let finder: AIToolFinder
    private let timeout: Duration
    private let cleanup = Cleanup()
    private let spare = Spare()

    public init(finder: AIToolFinder = .standard(), timeout: Duration = .seconds(60)) {
        self.finder = finder
        self.timeout = timeout
    }

    /// - Parameters:
    ///   - chosen: the tool to use; nil takes the first one installed.
    ///   - unfinished: the user is still writing the last sentence.
    public func run(
        _ action: RefineAction, _ input: RefineInput, with chosen: AITool? = nil,
        notesIn language: RefineLanguage, unfinished: Bool = false
    ) async throws(RefineError) -> RefineAnswer {
        try await reply(
            RefinePrompt.system(action, notesIn: language, unfinished: unfinished), input, chosen)
    }

    /// The words likely to come next at the caret, which is at the end of the selection; nil when
    /// there is no good guess.
    public func next(
        _ input: RefineInput, with chosen: AITool? = nil
    ) async throws(RefineError) -> String? {
        NextWords.cleaned(
            try await reply(NextWords.system, input, chosen).text, after: input.selection)
    }

    private func reply(
        _ system: String, _ input: RefineInput, _ chosen: AITool?
    ) async throws(RefineError) -> RefineAnswer {
        guard let (tool, url) = await finder.locate(chosen) else {
            throw Task.isCancelled ? .cancelled : .noTool
        }
        let message = AIRequest.message(
            tool, system: system,
            input: (try? RefinePrompt.user(input)) ?? "")
        // A tool started ahead may have ended meanwhile: then a fresh one is asked.
        if let ready = await spare.take(tool),
            let answer = try await ask(ready, message, last: false)
        {
            return answer
        }
        guard let launch = Self.launch(tool, url, home: finder.home),
            let answer = try await ask(launch, message, last: true)
        else { throw .failed }
        return answer
    }

    /// Starts the chosen tool now, so that the next `run` finds it ready: starting takes it one to
    /// three seconds. It is given no text and ends unused when `standby` is over.
    ///
    /// - Parameter count: how many to have ready, for requests made together.
    public func prepare(
        _ chosen: AITool? = nil, count: Int = 1, standby: Duration = .seconds(60)
    ) async {
        guard let (tool, url) = await finder.locate(chosen) else { return }
        for old in await spare.removeOthers(than: tool) { await discard(old) }
        while await spare.reserve(tool, upTo: count) {
            guard let launch = Self.launch(tool, url, home: finder.home) else {
                await spare.fill(nil)
                return
            }
            await spare.fill(launch)
            Task {
                try? await Task.sleep(for: standby)
                if await spare.remove(launch) { await discard(launch) }
            }
        }
    }

    /// The answer; nil when there is none and `last` is false.
    private func ask(
        _ launch: Launch, _ message: Data, last: Bool
    ) async throws(RefineError) -> RefineAnswer? {
        let late = OSAllocatedUnfairLock(initialState: false)
        let limit = timeout
        let timer = Task {
            try await Task.sleep(for: limit)
            late.withLock { $0 = true }
            launch.process.cancel()
        }
        defer { timer.cancel() }
        launch.input.give(message)
        let result = await withTaskCancellationHandler {
            await launch.process.value
        } onCancel: {
            launch.process.cancel()
        }
        switch result {
        case .success(let output):
            await forget(launch.tool, launch.url, output.out)
            if output.status == 0, let answer = AIRequest.answer(launch.tool, output.out) {
                return answer
            }
            guard last else { return nil }
            throw Self.asksToSignIn(output) ? .signedOut(launch.tool) : .failed
        case .failure(.cancelled(let partial)), .failure(.timedOut(let partial)):
            await forget(launch.tool, launch.url, partial)
            throw late.withLock { $0 } ? .timedOut : .cancelled
        case .failure(.notStarted):
            guard last else { return nil }
            throw .failed
        }
    }

    private func discard(_ launch: Launch?) async {
        guard let launch else { return }
        launch.process.cancel()
        if case .failure(.cancelled(let partial)) = await launch.process.value {
            await forget(launch.tool, launch.url, partial)
        }
    }

    /// A running tool that waits for its input.
    private struct Launch: Sendable {
        let id = UUID()
        let tool: AITool
        let url: URL
        let input: ChildProcess.Input
        let process: Task<Result<ChildProcess.Output, ChildProcess.Failure>, Never>
    }

    private static func launch(_ tool: AITool, _ url: URL, home: URL) -> Launch? {
        let files = FileManager.default
        let work = files.temporaryDirectory.appendingPathComponent("dau-\(UUID().uuidString)")
        let folder = work.appendingPathComponent("work")
        let codex =
            tool == .codex
            ? try? String(
                contentsOf: home.appendingPathComponent(".codex/config.toml"), encoding: .utf8)
            : nil
        let request = AIRequest(
            tool, folder: folder, codexServers: AIRequest.codexServers(in: codex ?? ""))
        do {
            try files.createDirectory(
                at: folder, withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])
            for (path, text) in request.files {
                let file = folder.appendingPathComponent(path)
                try files.createDirectory(
                    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: file)
            }
        } catch {
            try? files.removeItem(at: work)
            return nil
        }
        let input = ChildProcess.Input()
        let process = Task.detached { () -> Result<ChildProcess.Output, ChildProcess.Failure> in
            defer { try? FileManager.default.removeItem(at: work) }
            do throws(ChildProcess.Failure) {
                return .success(
                    try await ChildProcess.run(
                        url, request.arguments,
                        environment: environment(home: home, tool: url)
                            // Claude: no reasoning before a short answer.
                            .merging(["MAX_THINKING_TOKENS": "0"]) { $1 },
                        folder: folder, input: input, timeout: .seconds(600),
                        isDone: { AIRequest.isDone(tool, $0) }))
            } catch {
                return .failure(error)
            }
        }
        return Launch(tool: tool, url: url, input: input, process: process)
    }

    /// The tools started ahead, all the same one.
    private actor Spare {
        private var ready: [Launch] = []
        /// Being started: counted, so that two calls at once do not start too many.
        private var starting = 0

        func reserve(_ tool: AITool, upTo count: Int) -> Bool {
            guard ready.count + starting < count else { return false }
            starting += 1
            return true
        }
        func fill(_ launch: Launch?) {
            starting -= 1
            if let launch { ready.append(launch) }
        }
        /// The one started first, which is the likeliest to be ready.
        func take(_ tool: AITool) -> Launch? {
            guard ready.first?.tool == tool else { return nil }
            return ready.removeFirst()
        }
        func remove(_ old: Launch) -> Bool {
            let count = ready.count
            ready.removeAll { $0.id == old.id }
            return ready.count < count
        }
        func removeOthers(than tool: AITool?) -> [Launch] {
            defer { ready.removeAll { $0.tool != tool } }
            return ready.filter { $0.tool != tool }
        }
    }

    /// Ends a tool started ahead and waits until the copies the tools saved are deleted. Call it
    /// before Dấu quits.
    public func finishCleanup() async {
        for launch in await spare.removeOthers(than: nil) { await discard(launch) }
        await cleanup.finish()
    }

    /// Starts deleting the conversation a tool saved, by its ID: with the tool's own command,
    /// then the transcript that command leaves.
    private func forget(_ tool: AITool, _ url: URL, _ out: Data) async {
        guard let id = AIRequest.savedConversation(tool, out) else { return }
        let home = finder.home
        await cleanup.add {
            _ = try? await ChildProcess.run(
                url, ["conversations", "clean", "--yes", id],
                environment: Self.environment(home: home, tool: url), folder: home,
                input: .init(Data()),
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
