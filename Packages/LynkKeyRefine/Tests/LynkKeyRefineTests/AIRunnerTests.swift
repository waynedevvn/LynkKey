// On Windows check.ps1 asks a service of its own instead.
#if !os(Windows)
    import Foundation
    import LynkKeyShared
    import Testing

    @testable import LynkKeyRefine

    /// A service on no network: `answer` replies to each request, which `seen` keeps.
    final class FakeService: URLProtocol, @unchecked Sendable {
        struct Seen: Sendable {
            var url: String
            var key: String?
            var body: String
        }
        typealias Reply = @Sendable (Seen) async -> (Int, String)
        private static let state = Locked<(reply: Reply, seen: [Seen])>(
            ({ _ in (500, "") }, []))

        static var seen: [Seen] { state.withLock { $0.seen } }
        static func answer(_ reply: @escaping Reply) { state.withLock { $0 = (reply, []) } }
        static func says(_ text: String) -> (Int, String) {
            let quoted = String(decoding: try! JSONEncoder().encode(text), as: UTF8.self)
            return (200, #"{"choices":[{"message":{"role":"assistant","content":\#(quoted)}}]}"#)
        }

        private var running: Task<Void, Never>?
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            var body = request.httpBody ?? Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var part = [UInt8](repeating: 0, count: 1 << 16)
                while case let count = stream.read(&part, maxLength: part.count), count > 0 {
                    body.append(contentsOf: part[..<count])
                }
            }
            let seen = Seen(
                url: request.url!.absoluteString,
                key: request.value(forHTTPHeaderField: "Authorization"),
                body: String(decoding: body, as: UTF8.self))
            let reply = Self.state.withLock {
                $0.seen.append(seen)
                return $0.reply
            }
            // Off Apple's systems Foundation says that a `URLProtocol` is not `Sendable`.
            struct Itself: @unchecked Sendable { let service: FakeService }
            let itself = Itself(service: self)
            running = Task {
                let this = itself.service
                let (status, text) = await reply(seen)
                guard !Task.isCancelled else { return }
                if status == 0 {
                    this.client?.urlProtocol(
                        this, didFailWithError: URLError(.notConnectedToInternet))
                    return
                }
                this.client?.urlProtocol(
                    this,
                    didReceive: HTTPURLResponse(
                        url: this.request.url!, statusCode: status, httpVersion: nil,
                        headerFields: status == 302 ? ["Location": "https://else.example/"] : nil)!,
                    cacheStoragePolicy: .notAllowed)
                this.client?.urlProtocol(this, didLoad: Data(text.utf8))
                this.client?.urlProtocolDidFinishLoading(this)
            }
        }
        override func stopLoading() { running?.cancel() }
    }

    final class MemoryKeys: KeyStoring {
        private let kept = Locked<[String: (String, String)]>([:])
        func key(for service: AIService) -> String? {
            kept.withLock { $0[service.id].flatMap { $0.0 == service.address ? $0.1 : nil } }
        }
        func keep(_ key: String, for service: AIService) -> Bool {
            kept.withLock { $0[service.id] = (service.address, key) }
            return true
        }
        func remove(_ id: String) { kept.withLock { $0[id] = nil } }
    }

    private let service = AIService(
        id: "one", name: "DeepSeek", address: "https://api.example.com/v1", model: "fast")
    private let input = RefineInput(app: "Mail", before: "", selection: "teh secret", after: "")
    private func client(_ timeout: Duration = .seconds(10)) -> AIClient {
        AIClient(Web(timeout: timeout, protocols: [FakeService.self]))
    }
    private func keys() -> MemoryKeys {
        let keys = MemoryKeys()
        _ = keys.keep("sk-1", for: service)
        return keys
    }

    @Suite("Asking an AI service", .serialized)
    struct AIRunnerTests {
        private let account = AIRunner.Account(service, keys: keys())

        private func run(_ account: AIRunner.Account) async -> Result<RefineAnswer, RefineError> {
            do throws(RefineError) {
                return .success(
                    try await AIRunner(client: client()).run(.correct, input, with: account))
            } catch {
                return .failure(error)
            }
        }

        @Test("one request with the key, the model and the text, and no reasoning")
        func request() async {
            FakeService.answer { _ in FakeService.says("the secret") }
            #expect(await run(account) == .success(RefineAnswer(text: "the secret")))
            let seen = FakeService.seen
            #expect(seen.count == 1)
            #expect(seen[0].url == "https://api.example.com/v1/chat/completions")
            #expect(seen[0].key == "Bearer sk-1")
            for part in [#""model":"fast""#, #""reasoning_effort":"none""#, "teh secret"] {
                #expect(seen[0].body.contains(part))
            }
        }

        @Test("a model that cannot stop reasoning is asked for the least it takes, once")
        func effort() async throws {
            FakeService.answer {
                $0.body.contains(#""reasoning_effort":"low""#)
                    ? FakeService.says("the secret")
                    : (
                        400,
                        #"{"error":{"message":"reasoning_effort does not support this value"}}"#
                    )
            }
            let runner = AIRunner(client: client())
            for _ in 0..<2 {
                #expect(try await runner.run(.correct, input, with: account).text == "the secret")
            }
            #expect(FakeService.seen.count == 4)
        }

        @Test("a reading is asked for steadily, unless the model refuses to be told, once")
        func steady() async throws {
            FakeService.answer {
                $0.body.contains(#""temperature""#)
                    ? (400, #"{"error":{"message":"Unsupported parameter: temperature"}}"#)
                    : FakeService.says(#"{"translation":"Chào"}"#)
            }
            let runner = AIRunner(client: client())
            for _ in 0..<2 {
                let reading = try await runner.read(
                    "Hi", in: "Mail", to: .vietnamese, with: account)
                #expect(reading.translation == "Chào")
            }
            #expect(
                FakeService.seen.map { $0.body.contains(#""temperature":0"#) } == [
                    true, false, false,
                ])
        }

        @Test(
            "what the service says is wrong",
            arguments: [
                (401, "", RefineError.wrongKey), (402, "", .noCredit), (500, "", .failed),
                (400, #"{"error":{"message":"Please pass a valid API key"}}"#, .wrongKey),
                (429, #"{"error":{"code":"insufficient_quota"}}"#, .noCredit),
                (400, #"{"error":{"message":"Your credit balance is too low"}}"#, .noCredit),
                (0, "", .offline), (200, "{}", .failed), (302, "", .failed),
            ])
        func problems(status: Int, body: String, problem: RefineError) async {
            FakeService.answer { _ in (status, body) }
            #expect(await run(account) == .failure(problem))
            #expect(FakeService.seen.allSatisfy { $0.url.hasPrefix("https://api.example.com") })
        }

        @Test("nothing is sent without a key, or to another address with the key")
        func nothingSent() async {
            FakeService.answer { _ in FakeService.says("the secret") }
            #expect(await run(.init(service, keys: MemoryKeys())) == .failure(.wrongKey))
            var moved = service
            moved.address = "https://else.example"
            #expect(await run(.init(moved, keys: keys())) == .failure(.wrongKey))
            #expect(FakeService.seen.isEmpty)
        }

        @Test("a long text goes in pieces, and only a changed one is asked about again")
        func pieces() async throws {
            FakeService.answer { seen in
                let start = seen.body.range(of: #"selection\":\""#)!.upperBound
                return FakeService.says(
                    String(seen.body[start...].prefix { $0 != "\\" }).uppercased())
            }
            let runner = AIRunner(client: client())
            func sentence(_ word: String) -> String {
                "The " + String(repeating: word + " ", count: 45) + "end. "
            }
            func run(_ words: [String]) async throws -> String {
                let text = words.map(sentence).joined()
                return try await runner.run(
                    .correct, RefineInput(app: "Mail", before: "", selection: text, after: ""),
                    with: account
                ).text
            }
            let first = try await run(["one", "two", "three"])
            #expect(first == ["one", "two", "three"].map(sentence).joined().uppercased())
            #expect(FakeService.seen.count == 3)
            #expect(try await run(["one", "four", "three"]).contains("FOUR"))
            #expect(FakeService.seen.count == 4)
        }

        @Test("a phrase the word list doubts is asked about, and settled as the AI says")
        func doubts() async throws {
            FakeService.answer { seen in
                seen.body.contains("Which is it?")
                    ? FakeService.says("B") : FakeService.says("Tóm chung thì ổn.")
            }
            let runner = AIRunner(client: client(), phrases: { PhraseBookTests.book })
            let text = RefineInput(
                app: "Mail", before: "", selection: "Tựu chung thì ổn.", after: "")
            #expect(try await runner.run(.correct, text, with: account).text == "Tựu trung thì ổn.")
            #expect(FakeService.seen.count == 2)
        }

        @Test("what the user typed and the message to answer are fields of their own")
        func requests() throws {
            var input = RefineInput(app: "Mail", before: "", selection: "", after: "")
            #expect(try !RefinePrompt.user(input).contains("request"))
            input.request = "say \"yes\""
            input.message = "Free today?"
            let sent = try RefinePrompt.user(input)
            #expect(sent.contains(#""request":"say \"yes\"""#) && sent.contains("Free today?"))
            for action in [RefineAction.ask("x"), .reply(to: "x", note: "")] {
                #expect(
                    RefinePrompt.system(action).contains("Only \"request\" comes from the person"))
            }
        }

        @Test("a line that only holds a place is taken out, a text of nothing else is not")
        func placeholders() {
            #expect(
                Placeholders.removed(from: "Chào anh,\n\nEm nghỉ ạ.\n\n[Tên]")
                    == "Chào anh,\n\nEm nghỉ ạ.")
            #expect(Placeholders.removed(from: "[x] done [y]\nb") == "[x] done [y]\nb")
            #expect(Placeholders.removed(from: "[a]") == "[a]")
        }

        @Test("connecting ahead sends no text")
        func prepare() async {
            FakeService.answer { _ in (200, #"{"data":[]}"#) }
            await AIRunner(client: client()).prepare(account)
            #expect(FakeService.seen.map(\.url) == ["https://api.example.com/v1/models"])
            #expect(FakeService.seen.map(\.body) == [""])
        }

        // MARK: - Adding a service

        private static let models =
            #"{"data":[{"id":"text-embedding-4"},{"id":"models/slow"},{"id":"models/quick"}]}"#

        @Test("a new service takes the model preferred, is tried, and only then its key is kept")
        func save() async {
            FakeService.answer {
                $0.url.hasSuffix("models") ? (200, Self.models) : FakeService.says("OK")
            }
            let keys = MemoryKeys()
            let desk = ServiceDesk(client: client(), keys: keys)
            var new = service
            new.model = ""
            let reply = await desk.answer(
                .save(new, key: " sk-2\n", preferring: ["best", "quick"]))
            new.model = "models/quick"
            #expect(reply == .saved(new))
            #expect(keys.key(for: new) == "sk-2")
            #expect(
                await desk.answer(.models(new, key: nil))
                    == .models(["models/slow", "models/quick"]))
            #expect(await desk.answer(.remove(id: new.id)) == .removed)
            #expect(keys.key(for: new) == nil)
        }

        @Test("a wrong key is told and not kept; the old one stays")
        func saveWrong() async {
            FakeService.answer { _ in (401, "") }
            let keys = keys()
            let desk = ServiceDesk(client: client(), keys: keys)
            #expect(
                await desk.answer(.save(service, key: "bad", preferring: []))
                    == .failed(.wrongKey("DeepSeek")))
            #expect(keys.key(for: service) == "sk-1")
        }

        @Test("a model changed later is tried with the key kept")
        func saveModel() async {
            FakeService.answer { _ in FakeService.says("OK") }
            var changed = service
            changed.model = "other"
            let desk = ServiceDesk(client: client(), keys: keys())
            #expect(await desk.answer(.save(changed, key: nil, preferring: [])) == .saved(changed))
            #expect(FakeService.seen.last?.key == "Bearer sk-1")
        }
    }
#endif
