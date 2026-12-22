import DauRefine
import DauShared
import Foundation
import Testing

@testable import DauRefineApp

private actor FakeTool: WritingAsking {
    private(set) var corrected = 0
    let answer: String
    let words: String?
    init(_ answer: String, next words: String? = nil) {
        self.answer = answer
        self.words = words
    }
    func correct(_: RefineInput) async throws(RefineError) -> RefineAnswer {
        corrected += 1
        return RefineAnswer(text: answer)
    }
    func next(_: RefineInput) async throws(RefineError) -> String? { words }
    func prepare(_: Int) async {}
}

@Suite("Checking while the user writes (D46)")
@MainActor
struct WritingCheckerTests {
    private final class Sent { var messages: [RefineMessage] = [] }
    private let sent = Sent()
    private let grammar = WritingHelp(grammar: true)

    private func checker() -> WritingChecker {
        let sent = sent
        return WritingChecker(grammarWait: .milliseconds(20)) { sent.messages.append($0) }
    }
    private func request(_ text: String) -> RefineRequest {
        RefineRequest(
            id: UUID(), app: "a", before: "", selection: text, after: "", anchor: nil,
            caret: text.utf16.count)
    }

    @Test("spelling at once, then the AI tool's answer; opening gives that answer")
    func order() async {
        let checker = checker()
        let new = request("chị sem giúp, anh sao em gửi")
        checker.check(
            new, WritingHelp(spelling: true, grammar: true), app: "A",
            asking: FakeTool("chị xem giúp, anh sau em gửi"))
        #expect(sent.messages == [.found(id: new.id, count: 1)])
        await checker.settle()
        #expect(sent.messages.last == .found(id: new.id, count: 2))
        #expect(checker.open(UUID()) == nil)
        #expect(checker.open(new.id)?.answer.text == "chị xem giúp, anh sau em gửi")
        #expect(checker.open(new.id) == nil)
    }

    @Test("the same text is not asked about again, and a refused change does not come back")
    func again() async throws {
        let checker = checker()
        let tool = FakeTool("he goes home now")
        checker.check(request("he go hom now"), grammar, app: "A", asking: tool)
        await checker.settle()
        let changes = TextChanges(from: "he go hom now", to: "he goes home now").changes
        checker.refuse([try #require(changes.first)])
        let new = request("he go hom now")
        checker.check(new, grammar, app: "A", asking: tool)
        #expect(sent.messages.last == .found(id: new.id, count: 1))
        #expect(await tool.corrected == 1)
        #expect(checker.open(new.id)?.answer.text == "he go home now")
    }

    @Test("what the AI tool adds at the end is not a mistake")
    func ending() async {
        let checker = checker()
        let new = request("em gửi chị file")
        checker.check(new, grammar, app: "A", asking: FakeTool("em gửi chị file."))
        await checker.settle()
        #expect(sent.messages == [.found(id: new.id, count: 0)])
        let other = request("test giúp em nhé.")
        checker.check(other, grammar, app: "A", asking: FakeTool("test giúp em nhé!"))
        await checker.settle()
        #expect(sent.messages.last == .found(id: other.id, count: 0))
    }

    @Test("writing on cancels: nothing is sent and the tool is not asked")
    func cancel() async {
        let checker = checker()
        let tool = FakeTool("x", next: "y")
        let new = request("he go hom")
        checker.check(new, WritingHelp(grammar: true, next: true), app: "A", asking: tool)
        checker.cancel(UUID())
        checker.cancel(new.id)
        await checker.settle()
        try? await Task.sleep(for: .milliseconds(60))
        #expect(sent.messages.isEmpty)
        #expect(await tool.corrected == 0)
    }

    @Test("the next words are passed on")
    func next() async {
        let checker = checker()
        let new = request("vì trời mưa ")
        checker.check(
            new, WritingHelp(next: true), app: "A", asking: FakeTool("", next: "to quá"))
        await checker.settle()
        #expect(sent.messages == [.suggestion(id: new.id, text: "to quá")])
    }
}
