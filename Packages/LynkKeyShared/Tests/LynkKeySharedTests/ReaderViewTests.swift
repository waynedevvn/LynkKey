import Testing

@testable import LynkKeyShared

@Suite("How a reader takes a text")
struct ReaderViewTests {
    @Test("the parts named, in order, whatever else the AI says")
    func parts() {
        let view = ReaderView(
            "Here it is:\n**Unclear**: hạn chót nào?\ntone: lịch sự, hơi gấp\nbetter: -\nnote: x")
        #expect(view?.parts.map(\.part) == [.tone, .unclear])
        #expect(view?.parts.map(\.text) == ["lịch sự, hơi gấp", "hạn chót nào?"])
        #expect(ReaderView("Fine.") == nil)
    }
}
