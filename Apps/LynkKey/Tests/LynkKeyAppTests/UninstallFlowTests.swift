import Foundation
import Testing

@testable import LynkKey

@MainActor
@Suite("Uninstall flow (D16)")
struct UninstallFlowTests {
    @Test(
        "one step, with Lynk Key in use or not", arguments: [InputMethodStatus.selected, .enabled])
    func oneStep(status: InputMethodStatus) async {
        let installer = FakeInputMethodInstaller(status)
        installer.uninstallReport = UninstallReport(movedToTrash: true, dataDeleted: true)
        var opened = 0
        let actions = InputMethodActions(
            installer: installer, openKeyboardSettings: { opened += 1 })
        let outcome = await actions.performUninstall(deleteSettings: true)
        #expect(outcome == .done(UninstallReport(movedToTrash: true, dataDeleted: true)))
        #expect(installer.calls == ["uninstall+data"])
        #expect(opened == 0)
        #expect(!actions.isUninstalling)
    }

    @Test("a failure ends in the failure alert, and can be tried again")
    func failure() async {
        let installer = FakeInputMethodInstaller(.enabled, failure: .unavailable)
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        #expect(await actions.performUninstall(deleteSettings: false) == .failed)
        #expect(!actions.isUninstalling)
        installer.failure = nil
        #expect(await actions.performUninstall(deleteSettings: false) == .done(UninstallReport()))
    }
}
