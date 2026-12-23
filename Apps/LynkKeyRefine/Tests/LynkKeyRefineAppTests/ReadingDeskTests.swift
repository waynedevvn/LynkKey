import LynkKeyRefine
import LynkKeyShared
import Testing

@testable import LynkKeyRefineApp

@MainActor
@Suite("Reading desk (D47)")
struct ReadingDeskTests {
    private func desk(
        name: String = "AI",
        read: @escaping @Sendable (String) throws(RefineError) -> Reading = {
            text throws(RefineError)
            in Reading(kind: .message, translation: "dịch: " + text)
        }
    ) -> ReadingDesk {
        ReadingDesk {
            .init(name: name) { text, _, _ throws(RefineError) in
                try read(text)
            } answer: { message, note, _ throws(RefineError) in
                "\(note) → \(message)"
            }
        }
    }

    private func settle(_ isDone: () -> Bool) async {
        for _ in 0..<400 where !isDone() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("reads what it is given, without the space around it")
    func reads() async {
        let desk = desk()
        desk.open("  see you at 7\n", in: "Telegram")
        #expect(desk.state == .reading)
        await settle { desk.state != .reading }
        #expect(
            desk.state
                == .read(
                    Reading(kind: .message, translation: "dịch: see you at 7"), byThisMac: false))
    }

    @Test("a new text takes the place of the last one and of the answer to it")
    func replaces() async {
        let desk = desk()
        desk.open("one", in: "")
        await settle { desk.state != .reading }
        desk.note = "ok"
        desk.writeAnswer()
        await settle { desk.answer != .writing }
        #expect(desk.answer == .written("ok → one"))
        desk.open("two", in: "")
        #expect(desk.answer == .none)
        #expect(desk.note.isEmpty)
        await settle { desk.state != .reading }
        #expect(
            desk.state == .read(Reading(kind: .message, translation: "dịch: two"), byThisMac: false)
        )
    }

    @Test("nothing to answer, nothing asked")
    func emptyNote() async {
        let desk = desk()
        desk.open("one", in: "")
        desk.note = "  "
        desk.writeAnswer()
        #expect(desk.answer == .none)
    }

    @Test("a failure is told with the name of the service, and closing forgets the text")
    func failure() async {
        let desk = desk { _ throws(RefineError) in throw .wrongKey }
        desk.open("one", in: "")
        await settle { desk.state != .reading }
        #expect(desk.state == .failed(.wrongKey("AI")))
        desk.close()
        #expect(desk.text.isEmpty)
    }
}
