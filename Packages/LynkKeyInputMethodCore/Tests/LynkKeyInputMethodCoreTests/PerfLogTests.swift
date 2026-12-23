import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("PerfLog (per-key log switch, D8)")
struct PerfLogTests {
    /// Runs `body` with `LynkKeyPerfLog` set to `value` in the argument domain, which is volatile
    /// and outranks every persistent domain, so nothing is written to the user's defaults.
    private func withPerfLogKey(_ value: Bool, _ body: () -> Void) {
        let defaults = UserDefaults.standard
        let saved = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
        defaults.setVolatileDomain(
            saved.merging([PerfLog.defaultsKey: value]) { $1 },
            forName: UserDefaults.argumentDomain)
        defer {
            defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
            defaults.setVolatileDomain(saved, forName: UserDefaults.argumentDomain)
        }
        body()
    }

    @Test("off when LynkKeyPerfLog is off, in Debug builds too")
    func offWithoutTheKey() {
        withPerfLogKey(false) {
            #expect(!PerfLog().enabled)
        }
    }
}
