import CoreGraphics
import Testing

@testable import LynkKeyInputMethodCore

struct SelectionSpotTests {
    /// 20 units long, so a selection of ten ends about 74 points on.
    private let start = CGRect(x: 100, y: 500, width: 1, height: 20)

    private func spot(
        _ length: Int = 10, to pointer: CGPoint?, clicks: Int = 1, endsText: Bool = true
    ) -> SelectionSpot {
        SelectionSpot(
            start: start, length: length, pointer: pointer, clicks: clicks, endsText: endsText,
            right: 1_000)
    }

    @Test func standsOnTheLineAfterTheLastText() {
        let last = CGRect(x: 180, y: 500, width: 8, height: 20)
        #expect(SelectionSpot(last: last, next: nil) == .onLine(last))
        // The next character is on the next line, or is the line break itself.
        let below = CGRect(x: 100, y: 480, width: 8, height: 20)
        #expect(SelectionSpot(last: last, next: below) == .onLine(last))
        let lineBreak = CGRect(x: 188, y: 500, width: 0, height: 20)
        #expect(SelectionSpot(last: last, next: lineBreak) == .onLine(last))
    }

    @Test func leavesTheTextThatFollowsReadable() {
        let last = CGRect(x: 180, y: 500, width: 8, height: 20)
        let next = CGRect(x: 188, y: 500, width: 8, height: 20)
        #expect(SelectionSpot(last: last, next: next) == .underEnd(CGPoint(x: 188, y: 500)))
        #expect(
            spot(to: CGPoint(x: 150, y: 508), endsText: false)
                == .underEnd(CGPoint(x: 150, y: 500)))
    }

    @Test func endsWhereTheDragEnded() {
        let line = CGRect(x: 150, y: 500, width: 0, height: 20)
        #expect(spot(to: CGPoint(x: 150, y: 508)) == .onLine(line))
    }

    @Test func aDragPastTheTextStillEndsAtTheText() {
        guard case .onLine(let line) = spot(to: CGPoint(x: 900, y: 508)) else {
            Issue.record("not on the line")
            return
        }
        #expect(abs(line.minX - 174) < 1)
    }

    @Test func aSelectionMadeBackwardsEndsWhereItBegan() {
        let line = CGRect(x: 100, y: 500, width: 0, height: 20)
        #expect(spot(to: CGPoint(x: 30, y: 508)) == .onLine(line))
        #expect(spot(to: CGPoint(x: 30, y: 560)) == .onLine(line))
    }

    @Test func aDragDownEndsOnTheLineOfThePointer() {
        let line = CGRect(x: 60, y: 440, width: 0, height: 20)
        #expect(spot(80, to: CGPoint(x: 60, y: 450)) == .onLine(line))
    }

    @Test func aTripleClickInAParagraphCoversNoneOfIt() {
        // The pointer is in the middle of the text that the clicks selected.
        guard case .onLine(let line) = spot(to: CGPoint(x: 120, y: 508), clicks: 3) else {
            Issue.record("not on the line")
            return
        }
        #expect(line.minX > 170)
        #expect(spot(400, to: CGPoint(x: 120, y: 508), clicks: 3) == .overStart(start))
        #expect(spot(80, to: CGPoint(x: 120, y: 450), clicks: 3) == .overStart(start))
    }

    @Test func keysTellNoEnd() {
        #expect(spot(to: nil) == .overStart(start))
    }
}
