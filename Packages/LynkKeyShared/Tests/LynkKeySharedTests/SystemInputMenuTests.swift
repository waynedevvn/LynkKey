import Foundation
import Testing

@testable import LynkKeyShared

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
        var menu = SystemInputMenu(defaults: defaults)
        menu.read = { shown.value }
        menu.write = { shown.value = $0 }
        menu.hide()
        #expect(!menu.isVisible)
        #expect(menu.isHiddenByLynkKey)
        menu.giveBack()
        #expect(menu.isVisible)
        #expect(!menu.isHiddenByLynkKey)
        // Hidden by the user before.
        shown.value = false
        menu.hide()
        menu.giveBack()
        #expect(!menu.isVisible)
        // Shown by the user after Lynk Key hid it.
        shown.value = true
        menu.hide()
        shown.value = true
        menu.forget()
        menu.giveBack()
        #expect(menu.isVisible)
    }
}
