import Foundation
import Testing

@testable import LynkKey

@MainActor
@Suite("Tampered input method (D37)")
struct TamperedInputMethodTests {
    @Test("a copy without this app's signature shows the banner; Reinstall installs ours")
    func reinstall() async {
        let installer = FakeInputMethodInstaller(.enabled)
        installer.genuine = false
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        actions.checkInstalled()
        #expect(actions.installedTampered)
        await actions.reinstallInputMethod()
        #expect(installer.calls == ["install"])
        #expect(!actions.installedTampered)
        #expect(actions.reinstall == .idle)
    }

    @Test("a failed reinstall keeps the banner with the failure hint")
    func reinstallFails() async {
        let installer = FakeInputMethodInstaller(.enabled, failure: .invalidSignature)
        installer.genuine = false
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        actions.checkInstalled()
        await actions.reinstallInputMethod()
        #expect(actions.installedTampered)
        #expect(actions.reinstall == .failed)
    }

    @Test(
        "launch: a copy with a wrong signature is not replaced by the launch reconcile; the banner shows (D37)"
    )
    func launchKeepsBadCopy() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        installer.genuine = false
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        actions.startLaunchReconcile()
        actions.startLaunchReconcile()  // once per launch
        await actions.launchReconcileFinished()
        #expect(installer.calls == ["reconcile"])
        #expect(actions.installedTampered)
        // Every activation checks: a copy the user reinstalled clears the banner.
        installer.genuine = true
        actions.checkInstalled()
        #expect(!actions.installedTampered)
    }

    @Test("launch: a replaced copy raises no banner; a failed reconcile still checks")
    func launchReplaces() async {
        let installer = FakeInputMethodInstaller(.enabled)
        installer.reconcileOutcome = .replaced
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        actions.startLaunchReconcile()
        await actions.launchReconcileFinished()
        #expect(!actions.installedTampered)
        #expect(installer.status() == .enabled)

        let failing = FakeInputMethodInstaller(.enabled, failure: .failed("disk full"))
        failing.genuine = false
        let failingActions = InputMethodActions(installer: failing, openKeyboardSettings: {})
        failingActions.startLaunchReconcile()
        await failingActions.launchReconcileFinished()
        #expect(failingActions.installedTampered)
    }

    @Test(
        "a copy that is not the owner copy does not check the installed input method: no banner, and Reinstall installs nothing (D37)"
    )
    func notOwnerChecksNothing() async {
        let installer = FakeInputMethodInstaller(.enabled)
        installer.genuine = false
        installer.ownerCopy = false
        let actions = InputMethodActions(
            installer: installer, openKeyboardSettings: {},
            shortcut: { .unknown }, englishLayout: { nil })
        actions.startLaunchReconcile()
        await actions.launchReconcileFinished()
        actions.checkInstalled()
        #expect(!actions.installedTampered)
        await actions.reinstallInputMethod()
        #expect(installer.calls == ["reconcile"])
        #expect(actions.reinstall == .idle)
        // "Turn On Again" still works from such a copy.
        installer.current = .installed(version: nil)
        #expect(await actions.enableFromBanner() == false)
        #expect(installer.calls == ["reconcile", "enable"])
        #expect(actions.banner == .enabled)
    }

    @Test(
        "--tampered (captures): the forced banner survives the launch reconcile's check and later activations"
    )
    func forcedBannerStays() async {
        let installer = FakeInputMethodInstaller(.enabled)
        let actions = InputMethodActions(installer: installer, openKeyboardSettings: {})
        actions.forceTampered()
        actions.startLaunchReconcile()
        await actions.launchReconcileFinished()
        #expect(actions.installedTampered)
        actions.checkInstalled()
        #expect(actions.installedTampered)
    }

    @Test(
        "Turn On Again on an installed copy with a wrong signature enables nothing: the Reinstall banner shows; after Reinstall, Turn On Again enables (D37)"
    )
    func bannerEnableRefused() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        let actions = InputMethodActions(
            installer: installer, openKeyboardSettings: {},
            shortcut: { .unknown }, englishLayout: { nil })
        actions.checkInstalled()
        #expect(!actions.installedTampered)
        // Replaced after the last check.
        installer.genuine = false
        #expect(await actions.enableFromBanner() == false)
        #expect(installer.status() == .installed(version: nil))
        #expect(actions.installedTampered)
        #expect(actions.banner == .idle)
        await actions.reinstallInputMethod()
        #expect(!actions.installedTampered)
        #expect(await actions.enableFromBanner() == false)
        #expect(actions.banner == .enabled)
        #expect(installer.calls == ["enable", "install", "enable"])
    }

    @Test("the real files check: nothing installed counts as genuine")
    func notInstalled() {
        let files = FakeFiles()
        #expect(files.installedIsGenuine)
        files.installed = files.embedded
        files.genuine = false
        #expect(!files.installedIsGenuine)
    }
}
