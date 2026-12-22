import Darwin
import Foundation

/// One DeepSeek process for every request, spoken to in JSON-RPC over its pipes (`dsh --profile
/// sdk`). Started anew for each sentence it would cost a second of processor time each; open, it
/// waits idle. Each request is a session of its own, which it does not save.
actor DeepSeekServer {
    /// The official ways to sign in: the DeepSeek account, else the key stored in the app. Both go
    /// to DeepSeek's own server (`AIRequest.deepseekSettings`), whatever the app is set to use.
    static let routes = ["deepseek-account", "deepseek-official"]
    /// Sessions stay in the process's memory, so it is replaced after this many.
    static let most = 200

    private final class Running {
        let pid: pid_t
        let input: FileHandle
        let work: URL
        var isReady = false
        /// Requests that came before it was ready.
        var early: [Data] = []
        var waiting: [String: CheckedContinuation<Result<String, RefineError>, Never>] = [:]
        var served = 0

        init(pid: pid_t, input: FileHandle, work: URL) {
            (self.pid, self.input, self.work) = (pid, input, work)
        }
    }

    private var running: Running?
    private var route = 0

    func start(_ tool: URL, home: URL) {
        if let running, running.served >= Self.most, running.waiting.isEmpty { stop() }
        guard running == nil,
            let (work, folder, request) = AIRunner.workplace(.deepseek)
        else { return }
        guard
            let child = ChildProcess.Run.spawn(
                tool, request.arguments, AIRunner.environment(home: home, tool: tool), folder)
        else {
            try? FileManager.default.removeItem(at: work)
            return
        }
        let new = Running(pid: child.pid, input: child.input, work: work)
        running = new
        send(
            Call(
                id: "start", method: "initialize",
                params: .init(
                    cwd: folder.path, provider: Self.routes[route], model: "deepseek-flash",
                    reasoningEffort: "off", maxTokens: 8_000)), to: new, now: true)
        let pid = child.pid
        Thread.detachNewThread {
            // Nothing of it is used, but a full pipe would stop the tool.
            while let part = try? child.err.read(upToCount: 1 << 14), !part.isEmpty {}
        }
        // Through one stream, so that events are heard in the order they came.
        let (events, line) = AsyncStream.makeStream(of: Event.self)
        Thread.detachNewThread {
            var rest = Data()
            var part = [UInt8](repeating: 0, count: 1 << 16)
            while true {
                let count = read(child.out.fileDescriptor, &part, part.count)
                if count < 0, errno == EINTR { continue }
                guard count > 0 else { break }
                rest.append(contentsOf: part[..<count])
                while let end = rest.firstIndex(of: UInt8(ascii: "\n")) {
                    if let event = try? JSONDecoder().decode(Event.self, from: rest[..<end]) {
                        line.yield(event)
                    }
                    rest = Data(rest[rest.index(after: end)...])
                }
            }
            line.finish()
        }
        Task { [weak self] in
            for await event in events { await self?.heard(event, from: pid) }
            await self?.ended(pid)
            // Only now: until then the ID must stay the tool's, for `stop` to signal.
            Thread.detachNewThread {
                var status: Int32 = 0
                while waitpid(pid, &status, 0) < 0, errno == EINTR {}
            }
        }
    }

    func ask(
        _ message: String, at tool: URL, home: URL, timeout: Duration
    ) async throws(RefineError) -> String {
        let first = route
        let result = await once(message, tool, home, timeout)
        // Not signed in to an account: the stored key is the other official way.
        if case .failure(.signedOut) = result, route == first, route + 1 < Self.routes.count {
            route += 1
            stop()
            let second = await once(message, tool, home, timeout)
            if case .failure = second {
                route = first
                stop()
            }
            return try second.get()
        }
        return try result.get()
    }

    private func once(
        _ message: String, _ tool: URL, _ home: URL, _ timeout: Duration
    ) async -> Result<String, RefineError> {
        let session = UUID().uuidString.lowercased()
        let timer = Task {
            try await Task.sleep(for: timeout)
            finish(session, .failure(.timedOut))
        }
        defer { timer.cancel() }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                start(tool, home: home)
                guard !Task.isCancelled, let running else {
                    continuation.resume(
                        returning: .failure(Task.isCancelled ? .cancelled : .failed))
                    return
                }
                running.waiting[session] = continuation
                running.served += 1
                send(
                    Call(
                        id: session, method: "session/query",
                        params: .init(sessionId: session, contentBlocks: [.init(text: message)])),
                    to: running)
            }
        } onCancel: {
            Task { await finish(session, .failure(.cancelled)) }
        }
    }

    /// Ends the process and deletes its folder.
    func stop() {
        guard let old = running else { return }
        running = nil
        kill(-old.pid, SIGKILL)
        for continuation in old.waiting.values { continuation.resume(returning: .failure(.failed)) }
        old.waiting = [:]
        try? FileManager.default.removeItem(at: old.work)
    }

    private func ended(_ pid: pid_t) {
        guard running?.pid == pid else { return }
        stop()
    }

    private func finish(_ session: String, _ result: Result<String, RefineError>) {
        running?.waiting.removeValue(forKey: session)?.resume(returning: result)
    }

    private func send(_ call: Call, to running: Running, now: Bool = false) {
        guard let line = try? JSONEncoder().encode(call) + Data("\n".utf8) else { return }
        if now || running.isReady {
            try? running.input.write(contentsOf: line)
        } else {
            running.early.append(line)
        }
    }

    private func heard(_ event: Event, from pid: pid_t) {
        guard let running, running.pid == pid else { return }
        if event.id == "start" {
            guard event.error == nil else { return stop() }
            running.isReady = true
            for line in running.early { try? running.input.write(contentsOf: line) }
            running.early = []
        } else if let id = event.id, event.error != nil {
            finish(id, .failure(.failed))
        } else if let session = event.params?.sessionId, let data = event.params?.event {
            switch data.type {
            case "assistant/message":
                let text = (data.data?.message?.content ?? []).compactMap(\.text).joined()
                if text.contains(where: { !$0.isWhitespace }) { finish(session, .success(text)) }
            case "turn/end":
                // Does nothing after an answer: nobody waits then.
                let error = data.data?.reason?.error
                let signIn =
                    error?.code?.hasPrefix("ACCOUNT_") == true && error?.code != "ACCOUNT_QUOTA"
                    || error?.message?.contains("no API key") == true
                finish(session, .failure(signIn ? .signedOut(.deepseek) : .failed))
            default: break
            }
        }
    }

    // MARK: - Messages

    private struct Call: Encodable {
        var jsonrpc = "2.0"
        var id: String
        var method: String
        var params: Params

        struct Params: Encodable {
            var cwd: String?
            var provider: String?
            var model: String?
            var reasoningEffort: String?
            var maxTokens: Int?
            var sessionId: String?
            var contentBlocks: [Block]?
        }
        struct Block: Encodable {
            var type = "text"
            var text: String
        }
    }

    private struct Event: Decodable, Sendable {
        var id: String?
        var error: Failure?
        var params: Params?

        struct Params: Decodable {
            var sessionId: String?
            var event: SessionEvent?
        }
        struct SessionEvent: Decodable {
            var type: String
            var data: Body?
        }
        struct Body: Decodable {
            var message: Message?
            var reason: Reason?

            enum CodingKeys: String, CodingKey { case message, reason }
            /// Other events have other things under these names.
            init(from decoder: any Decoder) throws {
                let values = try decoder.container(keyedBy: CodingKeys.self)
                message = try? values.decode(Message.self, forKey: .message)
                reason = try? values.decode(Reason.self, forKey: .reason)
            }
        }
        struct Message: Decodable { var content: [Block] }
        struct Block: Decodable { var text: String? }
        struct Reason: Decodable { var error: Failure? }
        struct Failure: Decodable {
            var code: String?
            var message: String?

            enum CodingKeys: String, CodingKey { case code, message }
            init(from decoder: any Decoder) throws {
                let values = try? decoder.container(keyedBy: CodingKeys.self)
                code = try? values?.decode(String.self, forKey: .code)
                message = try? values?.decode(String.self, forKey: .message)
            }
        }
    }
}
