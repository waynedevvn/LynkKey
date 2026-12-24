import Testing

@testable import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("A mouse gesture that selects text (D46)")
struct SelectionGestureTests {
    private func gesture(to x: CGFloat, _ y: CGFloat = 0, clicks: Int = 1) -> Bool {
        var gesture = SelectionGesture()
        gesture.mouseDown(at: CGPoint(x: 0, y: 0))
        return gesture.mouseUp(at: CGPoint(x: x, y: y), clickCount: clicks)
    }

    @Test("a drag either way and a double click, not a click with a shaking hand")
    func kinds() {
        #expect(gesture(to: 40))
        #expect(gesture(to: -40))
        #expect(gesture(to: 0, 18))
        #expect(gesture(to: 0, clicks: 2))
        #expect(gesture(to: 0, clicks: 3))
        #expect(!gesture(to: 3, 3))
    }

    @Test("a release whose press was not seen does not count")
    func releaseAlone() {
        var gesture = SelectionGesture()
        let alone = gesture.mouseUp(at: CGPoint(x: 90, y: 0), clickCount: 1)
        gesture.mouseDown(at: CGPoint(x: 0, y: 0))
        _ = gesture.mouseUp(at: CGPoint(x: 90, y: 0), clickCount: 1)
        let again = gesture.mouseUp(at: CGPoint(x: 200, y: 0), clickCount: 1)
        #expect(!alone && !again)
    }
}
