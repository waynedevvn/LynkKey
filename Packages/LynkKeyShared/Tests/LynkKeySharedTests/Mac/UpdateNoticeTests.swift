import Foundation
import Testing

@testable import LynkKeyShared

@Suite("Notice of a new version")
struct UpdateNoticeTests {
    @Test("one look a day, and a change is told once")
    func daily() throws {
        let suite = TemporarySuite()
        let store = SettingsStore(defaults: suite.defaults, suiteName: suite.name)
        let heard = DispatchSemaphore(value: 0)
        let observer = try #require(
            store.observeChanges(on: DispatchQueue(label: "lynkkey.tests.update")) {
                heard.signal()
            })
        #expect(store.foundUpdate == nil && store.isTimeToLook())
        store.noteUpdate(200)
        #expect(heard.wait(timeout: .now() + 2) == .success)
        #expect(store.foundUpdate == 200 && !store.isTimeToLook())
        #expect(store.isTimeToLook(at: .now + 86_401))
        store.noteUpdate(200)
        #expect(heard.wait(timeout: .now() + 0.3) == .timedOut)
        store.noteUpdate(nil)
        #expect(heard.wait(timeout: .now() + 2) == .success)
        #expect(store.foundUpdate == nil)
        withExtendedLifetime(observer) {}
    }

    @Test("a clock that was set back does not stop the looks")
    func clockSetBack() {
        let suite = TemporarySuite()
        let store = SettingsStore(defaults: suite.defaults, suiteName: suite.name)
        store.noteUpdate(nil, at: .now + 10 * 86_400)
        #expect(store.isTimeToLook())
    }
}
