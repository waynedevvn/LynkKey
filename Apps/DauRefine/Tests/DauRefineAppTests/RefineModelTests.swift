import DauRefine
import Foundation
import Testing

@testable import DauRefineApp

/// Answers each action after its own delay and counts the requests.
private actor FakeAsking: RefineAsking {
    private(set) var asked: [RefineAction] = []
    var answers: [RefineAction: Result<RefineAnswer, RefineError>] = [:]
    var delays: [RefineAction: Duration] = [:]

    func set(_ action: RefineAction, _ answer: Result<RefineAnswer, RefineError>) {
        answers[action] = answer
    }
    func delay(_ action: RefineAction, _ delay: Duration) { delays[action] = delay }

    func ask(_ action: RefineAction, _: RefineInput) async throws(RefineError) -> RefineAnswer {
        asked.append(action)
        // Like a tool that ends late whatever the caller wants.
        if let delay = delays[action] {
            await Task.detached { try? await Task.sleep(for: delay) }.value
        }
        return try (answers[action] ?? .success(RefineAnswer(text: "he goes home"))).get()
    }
}

@Suite("The refine panel's state")
@MainActor
struct RefineModelTests {
    private let input = RefineInput(app: "Mail", before: "", selection: "he go hom", after: "")

    private func model(
        _ asking: FakeAsking, _ action: RefineAction = .correct,
        remember: @escaping (RefineAction) -> Void = { _ in },
        replace: @escaping (String) -> Void = { _ in }
    ) -> RefineModel {
        RefineModel(
            input: input, action: action, asking: asking, remember: remember, replace: replace)
    }

    @Test("with the AI switch off, known corrections show and nothing is ever asked")
    func offline() async {
        let asking = FakeAsking()
        let model = RefineModel(
            input: input, action: .correct, known: RefineAnswer(text: "he go home"),
            asking: asking, offersAI: false, replace: { _ in })
        #expect(model.result == "he go home")
        model.choose(.formal)
        model.retry()
        await model.settle()
        #expect(model.action == .correct)
        #expect(await asking.asked.isEmpty)
    }

    @Test("only the accepted changes are sent, and only once")
    func accept() async {
        var sent: [String] = []
        let model = model(FakeAsking(), replace: { sent.append($0) })
        #expect(model.phase == .working)
        model.accept()
        #expect(sent.isEmpty)
        await model.settle()
        guard case .changes(let changes, _) = model.phase else {
            Issue.record("\(model.phase)")
            return
        }
        #expect(changes.changes.map(\.before) == ["go", "hom"])
        model.toggle(changes.changes[0].id)
        model.accept()
        model.accept()
        #expect(sent == ["he go home"])
    }

    @Test("every change refused: nothing to replace or copy")
    func allRefused() async {
        let model = model(FakeAsking(), replace: { _ in Issue.record("replaced") })
        await model.settle()
        guard case .changes(let changes, _) = model.phase else { return }
        for change in changes.changes { model.toggle(change.id) }
        #expect(!model.canReplace)
        #expect(model.result == nil)
        model.accept()
    }

    @Test("the answer of an action the user left is dropped; an answer once given is kept")
    func switching() async {
        let asking = FakeAsking()
        await asking.delay(.correct, .milliseconds(200))
        await asking.set(.shorten, .success(RefineAnswer(text: "home")))
        var remembered: [RefineAction] = []
        let model = model(asking, remember: { remembered.append($0) })
        try? await Task.sleep(for: .milliseconds(50))
        model.choose(.shorten)
        await model.settle()
        #expect(model.result == "home")
        try? await Task.sleep(for: .milliseconds(300))
        #expect(model.action == .shorten)
        #expect(model.result == "home")
        model.choose(.correct)
        await model.settle()
        model.choose(.shorten)
        #expect(model.result == "home")
        #expect(await asking.asked.filter { $0 == .shorten }.count == 1)
        #expect(remembered == [.shorten, .correct, .shorten])
    }

    @Test("a failure is not kept: Try Again asks again")
    func retry() async {
        let asking = FakeAsking()
        await asking.set(.correct, .failure(.timedOut))
        let model = model(asking)
        await model.settle()
        #expect(model.phase == .failed(.timedOut))
        #expect(!model.canReplace)
        await asking.set(.correct, .success(RefineAnswer(text: "he goes home")))
        model.retry()
        await model.settle()
        #expect(model.result == "he goes home")
    }

    @Test("the text changed meanwhile: the result can only be copied")
    func changed() async {
        let model = model(FakeAsking())
        await model.settle()
        model.accept()
        model.replaced(ok: false)
        #expect(model.phase == .textChanged("he goes home"))
        #expect(model.result == "he goes home")
        #expect(!model.canReplace)
    }

    @Test("a remembered translation takes the direction of the new text")
    func direction() async {
        let model = model(FakeAsking(), .translate(.english))
        #expect(model.action == .translate(.vietnamese))
        model.choose(.translate(.english))
        await model.settle()
        #expect(model.phase == .translation("he goes home", note: ""))
    }

    @Test("a notice asks nothing")
    func notice() {
        let model = RefineModel(notice: .tooLong)
        model.choose(.shorten)
        model.accept()
        #expect(model.phase == .notice(.tooLong))
    }

    @Test("the panel stays on the screen: below the caret, else above it")
    func place() {
        let area = CGRect(x: 0, y: 50, width: 1_000, height: 700)
        let size = CGSize(width: 480, height: 200)
        func frame(_ x: CGFloat, _ y: CGFloat) -> CGRect {
            RefinePanel.frame(
                for: size, at: CGRect(x: x, y: y, width: 1, height: 20), in: area)
        }
        #expect(frame(100, 600).maxY == 594)
        #expect(frame(100, 120).minY == 146)
        for anchor in [(-50, -50), (990, 740), (500, 60), (2_000, 2_000)] {
            #expect(area.contains(frame(CGFloat(anchor.0), CGFloat(anchor.1))))
        }
    }
}
