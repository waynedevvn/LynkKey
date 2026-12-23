import Testing

@testable import LynkKeyInputMethodCore

@Suite("Calls back into the controller during a key or a reset (D18, KeyReentry)")
struct KeyReentryTests {
    @Test("idle: a call runs at once; busy: it runs after the body, in order, never nested")
    func deferral() {
        let r = KeyReentry()
        var order: [String] = []
        r.run { order.append("idle") }
        #expect(order == ["idle"] && !r.isBusy)
        r.run {
            order.append("outer")
            r.run {
                order.append("first")
                r.run { order.append("third") }  // kept by a kept call: after "second"
                order.append("first-end")
            }
            r.run { order.append("second") }
            #expect(r.key({ true }) == nil)  // a key inside: not handled
            order.append("outer-end")
        }
        #expect(order == ["idle", "outer", "outer-end", "first", "first-end", "second", "third"])
        #expect(!r.isBusy)
        #expect(r.key({ true }) == true)
    }
}
