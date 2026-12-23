import LynkKeyShared
import Testing

@Suite("OnceGate (fault logged once per process)")
struct OnceGateTests {
    private enum Fault: Hashable, Sendable {
        case sourceUnread
        case offMain(String)
    }

    @Test func passesEachFaultOnlyTheFirstTime() {
        let gate = OnceGate<Fault>()
        #expect(gate.firstTime(.sourceUnread))
        #expect(!gate.firstTime(.sourceUnread))
        #expect(!gate.firstTime(.sourceUnread))
    }

    @Test func faultsPassIndependently() {
        let gate = OnceGate<Fault>()
        #expect(gate.firstTime(.offMain("menu")))
        #expect(gate.firstTime(.offMain("frontmost-app")))
        #expect(gate.firstTime(.sourceUnread))
        #expect(!gate.firstTime(.offMain("menu")))
    }

    @Test func separateGatesDoNotShareState() {
        let first = OnceGate<Fault>()
        let second = OnceGate<Fault>()
        #expect(first.firstTime(.sourceUnread))
        #expect(second.firstTime(.sourceUnread))
    }

    @Test func passesOnceUnderConcurrentCalls() async {
        let gate = OnceGate<Fault>()
        let passes = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<100 {
                group.addTask { gate.firstTime(.sourceUnread) }
            }
            var count = 0
            for await passed in group where passed { count += 1 }
            return count
        }
        #expect(passes == 1)
    }
}
