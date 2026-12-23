import Foundation
import LynkKeyShared
import os

public enum RefineError: Error, Equatable, Sendable {
    /// The chosen tool, or any tool when none is chosen, is not installed.
    case noTool
    case signedOut(AITool)
    case timedOut
    case cancelled
    case failed
}

/// Sends one request to a tool of the user's. Lynk Key writes the text to no file; the tool gets no
/// project settings and a folder with nothing of the user's, so text that holds instructions has little to act with.
public struct AIRunner: Sendable {
    private let finder: AIToolFinder
    private let timeout: Duration
    private let cleanup = Cleanup()
    private let spare = Spare()
    private let server = DeepSeekServer()
    private let known = Known()
    private let phrases: Task<PhraseBook?, Never>

    /// - Parameter phrases: reads the word list whose phrases an AI tool is asked about; it runs
    ///   once, off the caller's thread.
    public init(
        finder: AIToolFinder = .standard(), timeout: Duration = .seconds(60),
        phrases: @escaping @Sendable () -> PhraseBook? = { nil }
    ) {
        self.finder = finder
        self.timeout = timeout
        self.phrases = Task.detached(operation: phrases)
    }

    /// - Parameters:
    ///   - chosen: the tool to use; nil takes the first one installed.
    ///   - unfinished: the user is still writing the last sentence.
    public func run(
        _ action: RefineAction, _ input: RefineInput, with chosen: AITool? = nil,
        unfinished: Bool = false
    ) async throws(RefineError) -> RefineAnswer {
        // Only DeepSeek answers several requests from one process.
        let tool = await finder.locate(chosen)?.0
        let pieces =
            action == .correct && tool == .deepseek
            ? TextPieces.split(input.selection) : [input.selection]
        guard pieces.count > 1 else {
            guard action == .correct, tool == .deepseek else {
                let system = RefinePrompt.system(action, unfinished: unfinished)
                return RefineAnswer(text: try await reply(system, input, chosen))
            }
            return RefineAnswer(text: try await corrected(input, chosen, unfinished))
        }
        let texts = await withTaskGroup(
            of: (Int, Result<String, RefineError>).self,
            returning: [Result<String, RefineError>].self
        ) { group in
            for index in pieces.indices {
                group.addTask {
                    (index, await piece(index, of: pieces, input, chosen, unfinished))
                }
            }
            var all = [Result<String, RefineError>](
                repeating: .failure(.failed), count: pieces.count)
            for await (index, text) in group { all[index] = text }
            return all
        }
        var whole = ""
        for text in texts { whole += try text.get() }
        return RefineAnswer(text: whole)
    }

    /// Corrects one piece with the others around it as context.
    private func piece(
        _ index: Int, of pieces: [String], _ input: RefineInput, _ chosen: AITool?,
        _ unfinished: Bool
    ) async -> Result<String, RefineError> {
        let isLast = unfinished && index == pieces.count - 1
        let text = pieces[index]
        guard text.contains(where: { !$0.isWhitespace }) else { return .success(text) }
        let key = "\(isLast)\u{0}\(input.app)\u{0}\(text)"
        if let known = await known.text(for: key) { return .success(known) }
        let around = RefineInput(
            app: input.app,
            before: String((input.before + pieces[..<index].joined()).suffix(300)),
            selection: text,
            after: String((pieces[(index + 1)...].joined() + input.after).prefix(150)))
        do throws(RefineError) {
            let new = TextPieces.keepingOuterSpace(
                of: text,
                in: try await corrected(around, chosen, isLast))
            await known.keep(new, for: key)
            return .success(new)
        } catch {
            return .failure(error)
        }
    }

    /// The corrected selection. What the word list doubts is asked about at the same time, one
    /// question each: told of a doubt inside the main request, the tool takes nearly all of them.
    private func corrected(
        _ input: RefineInput, _ chosen: AITool?, _ unfinished: Bool
    ) async throws(RefineError) -> String {
        async let mistakes = mistakes(in: input.selection, chosen, unfinished)
        let answer = try await reply(
            RefinePrompt.system(.correct, unfinished: unfinished), input, chosen)
        return await PhraseDoubt.settle(mistakes, in: input.selection, answer: answer)
    }

    private func mistakes(
        in text: String, _ chosen: AITool?, _ unfinished: Bool
    ) async -> [PhraseDoubt] {
        guard let (_, url) = await finder.locate(chosen), let book = await phrases.value
        else { return [] }
        let doubts = book.doubts(in: text)
            // The last word may be half written.
            .filter { !unfinished || !text.hasSuffix($0.written) }
            .prefix(Self.mostDoubts)
        return await withTaskGroup(of: PhraseDoubt?.self) { group in
            for doubt in doubts {
                group.addTask {
                    let answer = try? await server.ask(
                        RefinePrompt.question(doubt, in: text), at: url, home: finder.home,
                        timeout: Self.doubtTimeout)
                    return RefinePrompt.isMistake(answer) ? doubt : nil
                }
            }
            return await group.reduce(into: []) { if let doubt = $1 { $0.append(doubt) } }
        }
    }

    private static let mostDoubts = 6
    /// The correction does not wait longer for the answers about doubts.
    private static let doubtTimeout = Duration.seconds(3)

    /// Corrected pieces, in memory only and gone with the process.
    private actor Known {
        private var texts: [String: String] = [:]
        private var order: [String] = []
        func text(for key: String) -> String? { texts[key] }
        func keep(_ text: String, for key: String) {
            if texts.updateValue(text, forKey: key) == nil { order.append(key) }
            if order.count > 300 { texts[order.removeFirst()] = nil }
        }
    }

    /// The words likely to come next at the caret, which is at the end of the selection; nil when
    /// there is no good guess.
    public func next(
        _ input: RefineInput, with chosen: AITool? = nil
    ) async throws(RefineError) -> String? {
        NextWords.cleaned(
            try await reply(NextWords.system, input, chosen), after: input.selection)
    }

    private func reply(
        _ system: String, _ input: RefineInput, _ chosen: AITool?
    ) async throws(RefineError) -> String {
        guard let (tool, url) = await finder.locate(chosen) else {
            throw Task.isCancelled ? .cancelled : .noTool
        }
        let message = AIRequest.message(
            tool, system: system,
            input: (try? RefinePrompt.user(input)) ?? "")
        if tool == .deepseek {
            return try await server.ask(
                String(decoding: message, as: UTF8.self), at: url, home: finder.home,
                timeout: timeout)
        }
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
        guard tool != .deepseek else {
            await server.start(url, home: finder.home)
            return
        }
        await server.stop()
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
    ) async throws(RefineError) -> String? {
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
            if output.status == 0, let answer = AIRequest.reply(launch.tool, output.out) {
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
        let codex =
            tool == .codex
            ? try? String(
                contentsOf: home.appendingPathComponent(".codex/config.toml"), encoding: .utf8)
            : nil
        guard
            let (work, folder, request) = workplace(
                tool, codexServers: AIRequest.codexServers(in: codex ?? ""))
        else { return nil }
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

    /// A private folder for one tool, with the files it reads; `work` is what to delete.
    static func workplace(
        _ tool: AITool, codexServers: [String] = []
    ) -> (work: URL, folder: URL, request: AIRequest)? {
        let files = FileManager.default
        let work = files.temporaryDirectory.appendingPathComponent("lynkkey-\(UUID().uuidString)")
        let folder = work.appendingPathComponent("work")
        let request = AIRequest(tool, folder: folder, codexServers: codexServers)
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
        return (work, folder, request)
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
    /// before Lynk Key quits.
    public func finishCleanup() async {
        for launch in await spare.removeOthers(than: nil) { await discard(launch) }
        await server.stop()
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

    /// Only what the tools need: Lynk Key's own environment stays out. The tool's folder comes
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
