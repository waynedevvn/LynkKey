import Foundation
import Testing

@testable import LynkKeyShared

@Suite("Messages between the input method and the refine helper", .serialized)
@MainActor
struct RefinePortTests {
    static let id = UUID()
    static let messages: [RefineMessage] = [
        .refine(
            RefineRequest(
                id: id, app: "com.apple.mail", before: "Chào chị,\n", selection: "\"em\" gữi 👋",
                after: "", caret: 3), .translate(.english)),
        .prepare, .cancel(id: id), .ignore(Mistake(location: 5, before: "gữi", after: "gửi")),
        .answer(
            id: id, text: String(repeating: "ế ", count: 8_000),
            changes: [Mistake(location: 0, before: "a", after: "b", isSpelling: true)]),
        .failed(id: id, .signedOut("Claude")), .suggestion(id: id, text: "ạ"),
    ]

    private func until(_ condition: () -> Bool) async {
        for _ in 0..<800 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test("every message arrives whole and in order")
    func delivery() async throws {
        let name = "lynkkey.tests.refine." + UUID().uuidString
        var heard: [RefineMessage] = []
        let port = try #require(RefinePort(name: name) { heard.append($0) })
        for message in Self.messages { RefinePort.send(message, to: name) }
        await until { heard.count == Self.messages.count }
        #expect(heard == Self.messages)
        port.close()
    }

    @Test("a name has one listener, and is free again once closed")
    func oneListener() throws {
        let name = "lynkkey.tests.refine." + UUID().uuidString
        let first = try #require(RefinePort(name: name) { _ in })
        #expect(RefinePort(name: name) { _ in } == nil)
        first.close()
        first.close()
        let second = try #require(RefinePort(name: name) { _ in })
        second.close()
    }

    @Test("nobody listening is told, and a side that starts late is waited for")
    func nobody() async throws {
        let name = "lynkkey.tests.refine." + UUID().uuidString
        var undelivered = 0
        RefinePort.send(.prepare, to: name) { undelivered += 1 }
        await until { undelivered > 0 }
        #expect(undelivered == 1)
        var heard: [RefineMessage] = []
        RefinePort.send(.cancel(id: Self.id), to: name, waiting: 5) { undelivered += 1 }
        try await Task.sleep(for: .milliseconds(200))
        let port = try #require(RefinePort(name: name) { heard.append($0) })
        await until { !heard.isEmpty }
        #expect(heard == [.cancel(id: Self.id)])
        #expect(undelivered == 1)
        port.close()
    }

    @Test("sending to a side that is busy does not wait for it")
    func busy() async throws {
        let name = "lynkkey.tests.refine." + UUID().uuidString
        var heard = 0
        let port = try #require(RefinePort(name: name) { _ in heard += 1 })
        // This test holds the main thread, where the port listens.
        let time = ContinuousClock().measure {
            for _ in 0..<5 { RefinePort.send(.prepare, to: name) }
        }
        #expect(time < .milliseconds(200))
        await until { heard == 5 }
        #expect(heard == 5)
        port.close()
    }

    @Test("anything that is not a message is ignored")
    func garbage() async throws {
        let name = "lynkkey.tests.refine." + UUID().uuidString
        var heard: [RefineMessage] = []
        let port = try #require(RefinePort(name: name) { heard.append($0) })
        let remote = try #require(CFMessagePortCreateRemote(nil, name as CFString))
        for bytes in [Data(), Data("hello".utf8), Data(#"{"unknown":{}}"#.utf8)] {
            CFMessagePortSendRequest(remote, 0, bytes as CFData, 1, 0, nil, nil)
            try await Task.sleep(for: .milliseconds(20))
        }
        RefinePort.send(.prepare, to: name)
        await until { !heard.isEmpty }
        #expect(heard == [.prepare])
        port.close()
    }
}
