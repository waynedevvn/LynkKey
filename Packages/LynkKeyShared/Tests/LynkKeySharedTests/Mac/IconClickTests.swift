import Testing

@testable import LynkKeyShared

@Suite("A press of the icon in the menu bar")
struct IconClickTests {
    @Test("told as a click elsewhere first, it closes the panel and does not open it again")
    func outsideFirst() {
        var click = IconClick()
        let answers = [
            click.opens(at: 10), click.closes(at: 12), click.opens(at: 12.02),
            click.opens(at: 12.4),
        ]
        #expect(answers == [true, true, false, true])
    }

    @Test("the press that opened the panel does not close it when it is told late")
    func openingPress() {
        var click = IconClick()
        let answers = [click.opens(at: 10), click.closes(at: 10.02), click.closes(at: 10.6)]
        #expect(answers == [true, false, true])
    }
}
