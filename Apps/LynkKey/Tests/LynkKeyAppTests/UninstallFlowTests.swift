import Foundation
import Testing

@testable import LynkKey

@MainActor
@Suite("Uninstall flow (D16)")
struct UninstallFlowTests {
    func settle(_ condition: () -> Bool) async {
        for _ in 0..<400 where !condition() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test(
        "prepare, the sheet while the user removes Lynk Key, then finish: nothing removed before the entry is gone; nothing is switched or restored"
    )
    func waitsThenFinishes() async {
        let installer = FakeInputMethodInstaller(.selected)
        installer.stillListed = true
        installer.uninstallReport = UninstallReport(
            movedToTrash: true, stillEnabled: false, dataDeleted: true)
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        let run = Task { await actions.performUninstall(deleteSettings: true) }
        await settle { actions.isShowingUninstallSheet }
        #expect(actions.isShowingUninstallSheet)
        #expect(actions.isUninstalling)
        #expect(installer.calls == ["prepareUninstall", "wait"])
        #expect(installer.status() == .selected)

        installer.stillListed = false  // the user clicked "–"
        let outcome = await run.value
        #expect(
            outcome
                == .done(
                    UninstallReport(movedToTrash: true, stillEnabled: false, dataDeleted: true)))
        #expect(installer.calls == ["prepareUninstall", "wait", "finish+data"])
        #expect(!actions.isShowingUninstallSheet)
        #expect(!actions.isUninstalling)
    }

    @Test("Cancel Uninstall: the sheet closes and nothing is removed or switched")
    func cancel() async {
        let installer = FakeInputMethodInstaller(.enabled)
        installer.stillListed = true
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        let run = Task { await actions.performUninstall(deleteSettings: true) }
        await settle { actions.isShowingUninstallSheet }
        actions.cancelUninstall()
        #expect(await run.value == .cancelled)
        #expect(installer.calls == ["prepareUninstall", "wait"])
        #expect(installer.status() == .enabled)
        #expect(!actions.isShowingUninstallSheet)
        #expect(!actions.isUninstalling)
        // A later uninstall starts again.
        installer.stillListed = false
        #expect(await actions.performUninstall(deleteSettings: false) == .done(UninstallReport()))
    }

    @Test("the sheet's hint follows whether Lynk Key is the selected input source")
    func selectedHint() async {
        let installer = FakeInputMethodInstaller(.selected)
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        #expect(!actions.lynkKeyIsSelected)
        actions.refreshLynkKeyIsSelected()
        #expect(actions.lynkKeyIsSelected)
        installer.current = .enabled  // the user chose another keyboard
        actions.refreshLynkKeyIsSelected()
        #expect(!actions.lynkKeyIsSelected)
        // The sheet reads it when it shows, and it is cleared when the sheet closes.
        installer.current = .selected
        installer.stillListed = true
        let run = Task { await actions.performUninstall(deleteSettings: false) }
        await settle { actions.isShowingUninstallSheet }
        #expect(actions.lynkKeyIsSelected)
        actions.cancelUninstall()
        _ = await run.value
        #expect(!actions.lynkKeyIsSelected)
    }

    @Test("while the sheet waits, the hint follows the selection even when no notification comes")
    func selectionPolled() async {
        let installer = FakeInputMethodInstaller(.selected)
        installer.stillListed = true
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        actions.selectionPollInterval = .milliseconds(5)
        let run = Task { await actions.performUninstall(deleteSettings: false) }
        await settle { actions.lynkKeyIsSelected }
        #expect(actions.lynkKeyIsSelected)
        installer.current = .enabled  // the user switched away; no refresh call, no notification
        await settle { !actions.lynkKeyIsSelected }
        #expect(!actions.lynkKeyIsSelected)
        installer.current = .selected  // and back
        await settle { actions.lynkKeyIsSelected }
        #expect(actions.lynkKeyIsSelected)
        actions.cancelUninstall()
        _ = await run.value
        #expect(!actions.lynkKeyIsSelected)
    }

    @Test(
        "Lynk Key installed but not among the input sources: no System Settings, no sheet, straight to the removal (D16)"
    )
    func notListedSkipsTheSheet() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        installer.stillListed = false
        installer.uninstallReport = UninstallReport(
            movedToTrash: true, stillEnabled: false, dataDeleted: true)
        var opened = 0
        let actions = InputMethodActions(
            installer: installer, openKeyboardSettings: { opened += 1 },
            openInputSources: { opened += 1 })
        let outcome = await actions.performUninstall(deleteSettings: true)
        #expect(
            outcome
                == .done(
                    UninstallReport(movedToTrash: true, stillEnabled: false, dataDeleted: true)))
        #expect(installer.calls == ["finish+data"])
        #expect(opened == 0)
        #expect(!actions.isShowingUninstallSheet)
        #expect(!actions.isUninstalling)
    }

    @Test("Lynk Key listed: prepare (opens System Settings) and the sheet (D16)")
    func listedKeepsTheSheet() async {
        let installer = FakeInputMethodInstaller(.enabled)
        installer.stillListed = true
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        let run = Task { await actions.performUninstall(deleteSettings: false) }
        await settle { actions.isShowingUninstallSheet }
        #expect(installer.calls == ["prepareUninstall", "wait"])
        actions.cancelUninstall()
        #expect(await run.value == .cancelled)
    }

    @Test("a failed preparation or finish ends in the failure alert, no sheet left")
    func failure() async {
        let installer = FakeInputMethodInstaller(.enabled, failure: .unavailable)
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        #expect(await actions.performUninstall(deleteSettings: false) == .failed)
        #expect(!actions.isShowingUninstallSheet)
        #expect(!actions.isUninstalling)
    }

    @Test(
        "\"Mở System Settings\" on the sheet opens the Input Sources list, not the plain Keyboard pane"
    )
    func openInputSources() {
        final class Opened { var keyboard = 0, sources = 0 }
        let opened = Opened()
        let actions = InputMethodActions(
            installer: FakeInputMethodInstaller(.enabled),
            openKeyboardSettings: { opened.keyboard += 1 },
            openInputSources: { opened.sources += 1 })
        actions.showInputSources()
        #expect(opened.sources == 1)
        #expect(opened.keyboard == 0)
    }
}
