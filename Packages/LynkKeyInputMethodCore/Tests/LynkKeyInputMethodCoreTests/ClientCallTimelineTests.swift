import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("ClientCallTimeline")
struct ClientCallTimelineTests {
    @Test("keeps the first eight calls, counts the rest, and the last duration of each kind")
    func overflow() {
        var t = ClientCallTimeline()
        for i in 0..<10 {
            t.record(.selectedRange, startNs: UInt64(i * 100), endNs: UInt64(i * 100 + i))
        }
        t.record(.insertText, startNs: 5_000, endNs: 5_040)
        #expect(t.count == ClientCallTimeline.capacity)
        #expect(t.overflow == 3)
        #expect(t[7] == .init(call: .selectedRange, startNs: 700, endNs: 707))
        #expect(t.selectedRangeNs == 9)
        #expect(t.insertNs == 40)
        #expect(t.readNs == -1 && t.probeNs == -1 && t.waitNs == -1)
    }

    @Test("pauses add to slept time; the wait runs from the first pause to the last ask")
    func pauses() {
        var t = ClientCallTimeline()
        t.record(.selectedRange, startNs: 0, endNs: 10)
        t.notePause(startNs: 100, endNs: 1_100)
        t.record(.selectedRange, startNs: 1_100, endNs: 1_120)
        t.notePause(startNs: 1_200, endNs: 2_200)
        t.record(.selectedRange, startNs: 2_200, endNs: 2_230)
        #expect(t.sleptNs == 2_000)
        #expect(t.waitNs == 2_130)
        #expect(t.selectedRangeNs == 30)
    }
}
