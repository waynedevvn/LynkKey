import LynkKeyShared

#if os(Windows)
    import CWinHTTP
    import Dispatch
    import FoundationEssentials
#else
    import Foundation
#endif

/// Sends requests to an AI service, with what the system has for it. Keeps no cookie, cache or other
/// trace, and follows no redirect, which could take the text and the key to another server.
struct Web: Sendable {
    #if os(Windows)
        private let connection: Connection

        /// - Parameter timeout: how long the service may be silent.
        init(timeout: Duration) { connection = Connection(timeout: timeout) }

        /// The answer and its status; `body` is JSON, and without one it is a GET.
        func send(
            to url: URL, key: String, body: Data?
        ) async throws(RefineError) -> (Data, Int) {
            let (connection, running) = (connection, Running())
            let result = await withTaskCancellationHandler {
                await withCheckedContinuation { answer in
                    // The calls wait, so not on a thread of the tasks.
                    DispatchQueue.global().async {
                        answer.resume(
                            returning: Result { () throws(RefineError) in
                                try connection.send(to: url, key: key, body: body, running)
                            })
                    }
                }
            } onCancel: {
                running.cancel()
            }
            return try result.get()
        }

        /// The request that may have to end early: closing its handle ends the call that waits.
        private final class Running: @unchecked Sendable {
            private let lock = NSLock()
            private var handle: HINTERNET?
            private(set) var isCancelled = false

            /// False when it was cancelled before.
            func begin(_ handle: HINTERNET) -> Bool {
                lock.withLock {
                    if !isCancelled { self.handle = handle }
                    return !isCancelled
                }
            }
            /// True when the handle is still to be closed.
            func end() -> Bool {
                lock.withLock {
                    defer { handle = nil }
                    return handle != nil
                }
            }
            func cancel() {
                lock.withLock {
                    isCancelled = true
                    if let handle { WinHttpCloseHandle(handle) }
                    handle = nil
                }
            }
        }

        /// One session, which keeps the connection to the service open between requests.
        private final class Connection: @unchecked Sendable {
            // @unchecked: a WinHTTP session takes calls from any thread.
            private let session: HINTERNET?
            private static let mostBytes = 16 << 20

            init(timeout: Duration) {
                session = WinHttpOpen(
                    Web.wide("LynkKey"), DWORD(WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY), nil, nil, 0)
                let wait = Int32(clamping: timeout.components.seconds * 1000)
                WinHttpSetTimeouts(session, wait, wait, wait, wait)
                var formats = DWORD(
                    WINHTTP_DECOMPRESSION_FLAG_GZIP | WINHTTP_DECOMPRESSION_FLAG_DEFLATE)
                WinHttpSetOption(
                    session, DWORD(WINHTTP_OPTION_DECOMPRESSION), &formats,
                    DWORD(MemoryLayout<DWORD>.size))
            }

            deinit { WinHttpCloseHandle(session) }

            func send(
                to url: URL, key: String, body: Data?, _ running: Running
            ) throws(RefineError) -> (Data, Int) {
                guard let session, let host = url.host(percentEncoded: true) else { throw .failed }
                let isSecure = url.scheme?.lowercased() == "https"
                let port = url.port ?? (isSecure ? 443 : 80)
                var path = url.path(percentEncoded: true)
                if let query = url.query(percentEncoded: true) { path += "?" + query }
                guard
                    let server = WinHttpConnect(
                        session, Web.wide(host), INTERNET_PORT(clamping: port), 0)
                else { throw Self.problem(running) }
                defer { WinHttpCloseHandle(server) }
                guard
                    let request = WinHttpOpenRequest(
                        server, Web.wide(body == nil ? "GET" : "POST"), Web.wide(path), nil, nil,
                        nil,
                        isSecure ? DWORD(WINHTTP_FLAG_SECURE) : 0)
                else { throw Self.problem(running) }
                guard running.begin(request) else {
                    WinHttpCloseHandle(request)
                    throw .cancelled
                }
                defer { if running.end() { WinHttpCloseHandle(request) } }

                var without = DWORD(
                    WINHTTP_DISABLE_COOKIES | WINHTTP_DISABLE_REDIRECTS
                        | WINHTTP_DISABLE_AUTHENTICATION)
                var headers = "Authorization: Bearer \(key.filter { !$0.isNewline })\r\n"
                if body != nil { headers += "Content-Type: application/json\r\n" }
                var bytes = [UInt8](body ?? Data())
                let length = DWORD(bytes.count)
                guard
                    WinHttpSetOption(
                        request, DWORD(WINHTTP_OPTION_DISABLE_FEATURE), &without,
                        DWORD(MemoryLayout<DWORD>.size)),
                    WinHttpSendRequest(
                        request, Web.wide(headers), DWORD.max, &bytes, length, length, 0),
                    WinHttpReceiveResponse(request, nil)
                else { throw Self.problem(running) }

                var status: DWORD = 0
                var size = DWORD(MemoryLayout<DWORD>.size)
                guard
                    WinHttpQueryHeaders(
                        request,
                        DWORD(WINHTTP_QUERY_STATUS_CODE) | DWORD(WINHTTP_QUERY_FLAG_NUMBER),
                        nil, &status, &size, nil)
                else { throw Self.problem(running) }

                var answer = Data()
                var part = [UInt8](repeating: 0, count: 1 << 14)
                while true {
                    var count: DWORD = 0
                    guard WinHttpReadData(request, &part, DWORD(part.count), &count) else {
                        throw Self.problem(running)
                    }
                    if count == 0 { return (answer, Int(status)) }
                    answer.append(contentsOf: part[..<Int(count)])
                    guard answer.count <= Self.mostBytes else { throw .failed }
                }
            }

            private static func problem(_ running: Running) -> RefineError {
                let code = Int32(bitPattern: GetLastError())
                if running.isCancelled { return .cancelled }
                return switch code {
                case ERROR_WINHTTP_TIMEOUT: .timedOut
                case ERROR_WINHTTP_NAME_NOT_RESOLVED, ERROR_WINHTTP_CANNOT_CONNECT,
                    ERROR_WINHTTP_CONNECTION_ERROR:
                    .offline
                default: .failed
                }
            }
        }

        private static func wide(_ text: String) -> [WCHAR] { Array(text.utf16) + [0] }
    #else
        private let session: URLSession

        /// - Parameters:
        ///   - timeout: how long the service may be silent.
        ///   - protocols: answer in place of the network, in tests.
        init(timeout: Duration, protocols: [AnyClass]? = nil) {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = Double(timeout.components.seconds)
            configuration.httpCookieStorage = nil
            configuration.urlCache = nil
            if let protocols { configuration.protocolClasses = protocols }
            session = URLSession(
                configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        }

        /// The answer and its status; `body` is JSON, and without one it is a GET.
        func send(
            to url: URL, key: String, body: Data?
        ) async throws(RefineError) -> (Data, Int) {
            var request = URLRequest(url: url)
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            if let body {
                request.httpMethod = "POST"
                request.httpBody = body
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
            do {
                let (data, response) = try await session.data(for: request)
                return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
            } catch let error as URLError {
                switch error.code {
                case .cancelled: throw .cancelled
                case .timedOut: throw .timedOut
                case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost,
                    .networkConnectionLost, .dnsLookupFailed:
                    throw .offline
                default: throw .failed
                }
            } catch {
                throw Task.isCancelled ? .cancelled : .failed
            }
        }

        private final class NoRedirects: NSObject, URLSessionTaskDelegate {
            func urlSession(
                _ session: URLSession, task: URLSessionTask,
                willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
            ) async -> URLRequest? { nil }
        }
    #endif
}
