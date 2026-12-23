import Foundation
import LynkKeyRefine
import LynkKeyShared
import Testing

@testable import LynkKeyRefineApp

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
    func versions(_ input: RefineInput) async throws(RefineError) -> [String] {
        words.map { [$0] } ?? []
    }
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
            id: UUID(), app: "a", before: "", selection: text, after: "",
            caret: text.utf16.count)
    }

    /// The corrections last sent, "wrong>right".
    private var found: [String]? {
        guard case .found(_, let mistakes)? = sent.messages.last else { return nil }
        return mistakes.map { "\($0.location):\($0.before)>\($0.after)" }
    }

    @Test("spelling at once, then the AI's answer")
    func order() async {
        let checker = checker()
        checker.check(
            request("chị sem giúp, anh sao em gửi"), WritingHelp(spelling: true, grammar: true),
            app: "A", asking: FakeTool("chị xem giúp, anh sau em gửi"))
        #expect(found == ["4:sem>xem"])
        await checker.settle()
        #expect(found == ["4:sem>xem", "18:sao>sau"])
        guard case .found(_, let mistakes)? = sent.messages.last else { return }
        #expect(mistakes.map(\.isSpelling) == [true, false])
        #expect(sent.messages.count == 2)
    }

    @Test("other ways to say it come for the text asked about, none when there are none")
    func versions() async {
        let checker = checker()
        let asked = request("mai em nghỉ")
        checker.check(
            asked, WritingHelp(versions: true), app: "A",
            asking: FakeTool("", next: "Mai em xin nghỉ"))
        await checker.settle()
        #expect(sent.messages == [.versions(id: asked.id, ["Mai em xin nghỉ"])])
        checker.check(
            request("mai em nghỉ"), WritingHelp(versions: true), app: "A", asking: FakeTool(""))
        await checker.settle()
        #expect(sent.messages.count == 1)
    }

    @Test("the same text is not asked about again, and a refused change does not come back")
    func again() async {
        let checker = checker()
        let tool = FakeTool("he goes home now")
        checker.check(request("he go hom now"), grammar, app: "A", asking: tool)
        await checker.settle()
        #expect(found == ["3:go>goes", "6:hom>home"])
        checker.refuse(Mistake(location: 3, before: "go", after: "goes"))
        checker.check(request("he go hom now"), grammar, app: "A", asking: tool)
        #expect(found == ["6:hom>home"])
        #expect(await tool.corrected == 1)
    }

    @Test("what the AI tool adds at the end is not a mistake, nor is one mark for another")
    func ending() async {
        let checker = checker()
        checker.check(
            request("em gửi chị file"), grammar, app: "A", asking: FakeTool("em gửi chị file."))
        await checker.settle()
        #expect(found == [])
        checker.check(
            request("test giúp em nhé."), grammar, app: "A", asking: FakeTool("test giúp em nhé!"))
        await checker.settle()
        #expect(found == [])
    }

    @Test(
        "capitals and marks are not mistakes while writing; another word is",
        arguments: [
            ("vô Mimi nhìn qua nút này á", "Vô Mimi, nhìn qua nút này á.", 0),
            ("its raining so i left", "It's raining, so I left", 1),
            ("mai sao em gửi", "Mai sau em gửi", 1),
            ("đẹp á mà em", "đẹp mà em", 0), ("chị xem này nhé ", "chị xem này đi", 0),
        ])
    func taste(text: String, corrected: String, count: Int) async {
        let checker = checker()
        checker.check(
            request(text), WritingHelp(grammar: true), app: "", asking: FakeTool(corrected))
        await checker.settle()
        #expect(found?.count == count)
    }

    @Test("an answer: the new text, and its changed words with the old ones to go back to")
    func answer() {
        let new = request("he go hom ")
        let answer = RefineAnswer(text: "he goes home")
        #expect(
            RefineController.answer(answer, to: new, .correct)
                == .answer(
                    id: new.id, text: "he goes home ",
                    changes: [
                        Mistake(location: 3, before: "goes", after: "go"),
                        Mistake(location: 8, before: "home", after: "hom"),
                    ]))
        #expect(
            RefineController.answer(answer, to: new, .formal)
                == .answer(id: new.id, text: "he goes home ", changes: []))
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
