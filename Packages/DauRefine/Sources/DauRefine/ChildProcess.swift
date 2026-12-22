import Darwin
import Foundation
import os

/// One run of a command-line tool in a process group of its own, so that ending it also ends
/// what it started: `codex` is a script around the real program.
enum ChildProcess {
    struct Output: Sendable {
        var status: Int32
        var out: Data
        var err: Data
    }

    /// `timedOut` and `cancelled` carry what the tool had printed by then.
    enum Failure: Error {
        case notStarted
        case timedOut(Data)
        case cancelled(Data)
    }

    /// What goes to the tool's stdin, given once and perhaps long after the tool started.
    final class Input: Sendable {
        private let data = OSAllocatedUnfairLock<Data?>(initialState: nil)
        private let given = DispatchSemaphore(value: 0)

        init() {}
        convenience init(_ data: Data) {
            self.init()
            give(data)
        }

        func give(_ new: Data) {
            let first = data.withLock { data in
                defer { data = data ?? new }
                return data == nil
            }
            if first { given.signal() }
        }

        fileprivate func wait() -> Data {
            given.wait()
            return data.withLock { $0 } ?? Data()
        }
    }

    /// Runs `tool` with exactly `environment`, gives it `input` and waits for its end. Returns
    /// at `timeout` or on cancellation without waiting for the tool to obey, and as soon as
    /// `isDone` says the output holds all that is needed: the tool then ends by itself.
    static func run(
        _ tool: URL, _ arguments: [String], environment: [String: String], folder: URL,
        input: Input, timeout: Duration, isDone: @escaping @Sendable (Data) -> Bool = { _ in false }
    ) async throws(Failure) -> Output {
        let run = Run()
        let result: Result<Output, Failure> = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                run.start(
                    tool, arguments, environment, folder, input, timeout, isDone, continuation)
            }
        } onCancel: {
            run.end { .cancelled($0) }
        }
        return try result.get()
    }

    private final class Run: @unchecked Sendable {
        // @unchecked: every property is read and written under `lock`.
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Result<Output, Failure>, Never>?
        private var early: Failure?
        private var out = Data()
        /// The group to signal; 0 before the start and once the tool is reaped, when its ID
        /// may belong to another process.
        private var group: pid_t = 0

        func start(
            _ tool: URL, _ arguments: [String], _ environment: [String: String], _ folder: URL,
            _ input: Input, _ timeout: Duration, _ isDone: @escaping @Sendable (Data) -> Bool,
            _ continuation: CheckedContinuation<Result<Output, Failure>, Never>
        ) {
            lock.lock()
            if let early {
                lock.unlock()
                continuation.resume(returning: .failure(early))
                return
            }
            guard let child = Self.spawn(tool, arguments, environment, folder) else {
                lock.unlock()
                continuation.resume(returning: .failure(.notStarted))
                return
            }
            self.continuation = continuation
            group = child.pid
            lock.unlock()

            DispatchQueue.global().asyncAfter(deadline: .now() + timeout.interval) {
                self.end { .timedOut($0) }
            }
            Thread.detachNewThread {
                try? child.input.write(contentsOf: input.wait())
                try? child.input.close()
            }
            let err = Collected()
            let readErr = DispatchSemaphore(value: 0)
            Thread.detachNewThread {
                err.data = (try? child.err.readToEnd()) ?? Data()
                readErr.signal()
            }
            Thread.detachNewThread {
                // As it comes, not `read(upToCount:)`, which waits for that much: a request cut
                // short needs what was printed so far.
                var part = [UInt8](repeating: 0, count: 1 << 16)
                while true {
                    let count = read(child.out.fileDescriptor, &part, part.count)
                    if count < 0, errno == EINTR { continue }
                    guard count > 0 else { break }
                    self.lock.withLock {
                        self.out.append(contentsOf: part[..<count])
                        guard let waiting = self.continuation, isDone(self.out) else { return }
                        waiting.resume(
                            returning: .success(Output(status: 0, out: self.out, err: Data())))
                        self.continuation = nil
                    }
                }
                readErr.wait()
                self.reap(child.pid, err.data)
                input.give(Data())  // ends the writer of a tool that was never asked
            }
        }

        /// Ends the tool early; the caller gets `failure` at once. SIGKILL, not SIGTERM first: an
        /// interactive shell ignores SIGTERM, and Dấu may quit before a second signal is due. The
        /// tools keep no session, so nothing is lost.
        func end(_ make: (Data) -> Failure) {
            lock.lock()
            defer { lock.unlock() }
            let failure = make(out)
            early = early ?? failure
            guard group != 0 else { return }
            kill(-group, SIGKILL)
            continuation?.resume(returning: .failure(failure))
            continuation = nil
        }

        /// Both pipes are closed: the tool has ended or is about to.
        private func reap(_ pid: pid_t, _ err: Data) {
            // Wait without reaping first, so the ID stays the tool's until `group` is cleared.
            var info = siginfo_t()
            while waitid(P_PID, id_t(pid), &info, WEXITED | WNOWAIT) != 0, errno == EINTR {}
            lock.lock()
            defer { lock.unlock() }
            group = 0
            var status: Int32 = 0
            while waitpid(pid, &status, 0) < 0, errno == EINTR {}
            let exited = status & 0x7F == 0
            continuation?.resume(
                returning: .success(
                    Output(status: exited ? (status >> 8) & 0xFF : -1, out: out, err: err)))
            continuation = nil
        }

        private static func spawn(
            _ tool: URL, _ arguments: [String], _ environment: [String: String], _ folder: URL
        ) -> (pid: pid_t, input: FileHandle, out: FileHandle, err: FileHandle)? {
            let (input, out, err) = (Pipe(), Pipe(), Pipe())
            // A tool that ends without reading must not end Dấu with SIGPIPE.
            _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)

            var files: posix_spawn_file_actions_t?
            posix_spawn_file_actions_init(&files)
            defer { posix_spawn_file_actions_destroy(&files) }
            posix_spawn_file_actions_adddup2(&files, input.fileHandleForReading.fileDescriptor, 0)
            posix_spawn_file_actions_adddup2(&files, out.fileHandleForWriting.fileDescriptor, 1)
            posix_spawn_file_actions_adddup2(&files, err.fileHandleForWriting.fileDescriptor, 2)
            posix_spawn_file_actions_addchdir_np(&files, folder.path)

            var attributes: posix_spawnattr_t?
            posix_spawnattr_init(&attributes)
            defer { posix_spawnattr_destroy(&attributes) }
            posix_spawnattr_setflags(
                &attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT))
            posix_spawnattr_setpgroup(&attributes, 0)

            var argv = ([tool.path] + arguments).map { strdup($0) } + [nil]
            var envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
            defer { for string in argv + envp { free(string) } }
            var pid: pid_t = 0
            guard posix_spawn(&pid, tool.path, &files, &attributes, &argv, &envp) == 0 else {
                return nil
            }
            // The tool holds its own ends now: reads end when it does.
            try? input.fileHandleForReading.close()
            try? out.fileHandleForWriting.close()
            try? err.fileHandleForWriting.close()
            return (
                pid, input.fileHandleForWriting, out.fileHandleForReading, err.fileHandleForReading
            )
        }
    }

    /// Written by one thread, read after its semaphore.
    private final class Collected: @unchecked Sendable { var data = Data() }
}

extension Duration {
    fileprivate var interval: DispatchTimeInterval {
        .milliseconds(
            Int(components.seconds * 1000 + components.attoseconds / 1_000_000_000_000_000))
    }
}
