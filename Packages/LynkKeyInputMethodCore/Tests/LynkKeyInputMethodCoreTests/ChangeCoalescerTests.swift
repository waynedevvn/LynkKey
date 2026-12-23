import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Settings change notifications in a burst (ChangeCoalescer)")
struct ChangeCoalescerTests {
    @Test("a burst schedules one reload; a change after the reload starts schedules another")
    func burst() {
        var c = ChangeCoalescer()
        let first = c.noteChange()
        #expect(first)
        var later = 0
        for _ in 0..<1000 where c.noteChange() { later += 1 }
        #expect(later == 0)
        c.willReload()
        let next = c.noteChange()
        #expect(next)
        #expect(c.isScheduled)
    }
}
