import Foundation
import Testing

@testable import LynkKey

@Suite("The system's input menu")
struct SystemInputMenuTests {
    private final class Shown: @unchecked Sendable { var value = true }

    @Test("given back only when Lynk Key hid it")
    func givingBack() throws {
        let suite = "lynkkey.tests.inputmenu"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let shown = Shown()
        let menu = SystemInputMenu(
            defaults: defaults, read: { shown.value }, write: { shown.value = $0 })
        menu.hide()
        #expect(!menu.isVisible)
        menu.giveBack()
        #expect(menu.isVisible)
        // Hidden by the user before.
        shown.value = false
        menu.hide()
        menu.giveBack()
        #expect(!menu.isVisible)
    }
}
