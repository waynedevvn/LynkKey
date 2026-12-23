import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

/// `OnboardingFlow` (D14) and `LaunchRouter` on fake services.
@MainActor
@Suite("Onboarding flow")
struct OnboardingFlowTests {
    let openKey = FakeInputMethodDetector.running("OpenKey", bundleID: "com.tuyenmai.openkey")

    final class Opened { var count = 0 }
    let opened = Opened()

    func flow(
        _ found: [DetectedInputMethod] = [], status: InputMethodStatus = .notInstalled,
        failure: InputMethodInstallerError? = nil,
        shortcut: InputSourceShortcut.Reading = .unknown
    )
        -> (OnboardingFlow, FakeInputMethodDetector, FakeInputMethodInstaller)
    {
        let detector = FakeInputMethodDetector(found)
        let installer = FakeInputMethodInstaller(status, failure: failure)
        let opened = self.opened
        let flow = OnboardingFlow(
            detector: detector, installer: installer,
            shortcut: { shortcut }, englishLayout: { "U.S." },
            openKeyboardSettings: { opened.count += 1 })
        return (flow, detector, installer)
    }

    @Test("step 1 shows only while another input method runs")
    func conflictStepOnlyWhenRunning() {
        let (withConflict, _, _) = flow([openKey])
        withConflict.start()
        #expect(withConflict.step == .oldInputMethods)
        #expect(withConflict.conflicts.map(\.name) == ["OpenKey"])

        let installedOnly = DetectedInputMethod(
            name: "EVKey", bundleID: "x", isRunning: false, quitSteps: [])
        let (clear, _, _) = flow([installedOnly])
        clear.start()
        #expect(clear.step == .enable)
        #expect(clear.conflicts.isEmpty)
        #expect(clear.state(of: .oldInputMethods) == .done)
    }

    @Test("rechecking moves on once the other input method has quit")
    func recheck() {
        let (flow, detector, _) = flow([openKey])
        flow.start()
        flow.recheck()
        #expect(flow.step == .oldInputMethods)
        detector.found = []
        flow.refresh()  // the window became active again
        #expect(flow.step == .enable)
        #expect(flow.state(of: .oldInputMethods) == .done)
    }

    @Test("skipping keeps step 1 not done")
    func skip() {
        let (flow, _, _) = flow([openKey])
        flow.start()
        flow.skip()
        #expect(flow.step == .enable)
        #expect(flow.state(of: .oldInputMethods) == .pending)
        #expect(flow.state(of: .enable) == .current)
    }

    /// Lets the main actor run until `condition` holds (the fake installer waits on a timer).
    func settle(_ condition: () -> Bool) async {
        for _ in 0..<400 where !condition() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("enable installs first when needed, then step 2 is done and goes on")
    func enableThenNext() async {
        let (flow, _, installer) = flow(status: .notInstalled)
        flow.start()
        flow.next()  // not enabled yet: stays
        #expect(flow.step == .enable)
        #expect(flow.enableScreen == .ready)

        await flow.enable()
        #expect(installer.calls == ["install", "enable"])
        #expect(flow.status == .enabled)
        #expect(flow.enableScreen == .done)
        #expect(!flow.failed)
        #expect(!flow.isWorking)

        flow.next()
        #expect(flow.step == .typing)
        #expect(flow.state(of: .enable) == .done)
        #expect(flow.state(of: .typing) == .current)
    }

    @Test("clicking waits for the user's Allow: waiting, then done")
    func waitsForAllow() async {
        let (flow, _, installer) = flow(status: .installed(version: nil))
        installer.enableWaits = true
        flow.start()
        let run = Task { await flow.enable() }
        await settle { installer.enableWaiting }
        #expect(flow.isWorking)
        #expect(flow.enableScreen == .waiting)
        flow.next()  // not enabled yet
        #expect(flow.step == .enable)

        installer.release = .enabled
        await run.value
        #expect(!flow.isWorking)
        #expect(flow.enableScreen == .done)
        #expect(flow.problem == nil)
    }

    @Test(
        "the wait ends with Lynk Key still off: failed screen, nothing opened by itself; macOS turning it on later is noticed"
    )
    func waitExpires() async {
        let (flow, _, installer) = flow(status: .installed(version: nil))
        installer.enableOutcome = .notEnabled
        flow.start()
        await flow.enable()
        #expect(flow.problem == .notEnabled)
        #expect(flow.enableScreen == .notEnabled)
        #expect(opened.count == 0)
        flow.next()
        #expect(flow.step == .enable)
        // "Open %@" only opens the Keyboard pane (N4).
        flow.openSystemSettings()
        #expect(opened.count == 1)
        // The user added Lynk Key by hand: the window notices and shows step 2 done.
        installer.current = .enabled
        flow.refresh()
        #expect(flow.problem == nil)
        #expect(flow.enableScreen == .done)
        flow.next()
        #expect(flow.step == .typing)
    }

    @Test("not listed by macOS: the same failed screen, nothing opened")
    func notListed() async {
        let (flow, _, installer) = flow(status: .notInstalled)
        installer.enableOutcome = .notListed
        flow.start()
        await flow.enable()
        #expect(installer.calls == ["install", "enable"])
        #expect(flow.problem == .notListed)
        #expect(flow.enableScreen == .notEnabled)
        #expect(opened.count == 0)
    }

    @Test("Try Again cancels the wait that is running and asks again")
    func retryCancelsTheOldWait() async {
        let (flow, _, installer) = flow(status: .installed(version: nil))
        installer.enableWaits = true
        flow.start()
        let first = Task { await flow.enable() }
        await settle { installer.enableWaiting }
        let second = Task { await flow.enable() }
        // The first run was cancelled and left no state behind; the second is waiting.
        await first.value
        #expect(flow.isWorking)
        #expect(flow.problem == nil)
        #expect(flow.enableScreen == .waiting)
        await settle { installer.enableWaiting }
        #expect(installer.calls == ["enable", "enable"])

        installer.release = .enabled
        await second.value
        #expect(flow.enableScreen == .done)
        #expect(!flow.isWorking)
    }

    @Test("an input method started after step 1 was passed does not bring step 1 back")
    func noStepOneLater() {
        let (flow, detector, _) = flow(status: .installed(version: nil))
        flow.start()
        detector.found = [openKey]
        flow.refresh()
        #expect(flow.step == .enable)
    }

    @Test(
        "the error's detail is words only (the status code stays in the log), each kind of error described"
    )
    func errorDetailWords() async {
        let (flow, _, _) = flow(
            status: .installed(version: nil), failure: .failed("TISRegisterInputSource -50"))
        flow.start()
        await flow.enable()
        #expect(flow.enableScreen == .error)
        #expect(
            flow.errorDetail
                == InputMethodInstallerError.failed("TISRegisterInputSource -50").detail)
        #expect(flow.errorDetail?.contains("TIS") == false)
        #expect(
            OnboardingFlow.describe(InputMethodInstallerError.invalidSignature).isEmpty == false)
        let other = OnboardingFlow.describe(CocoaError(.fileWriteNoPermission))
        #expect(other == "Something went wrong while copying or registering the input method.")
        #expect(Catalog.text(other, "vi") == "Có lỗi khi sao chép hoặc đăng ký bộ gõ.")
        #expect(InputMethodInstallerError.failed("swap errno 13").detail.contains("errno") == false)
    }

    // MARK: "Reinstall" on the install error: one rule for every cause (D37, docs/internal/UI.md "Lỗi cài")

    @Test(
        "copy failed: Reinstall copies the input method again and enables nothing; Turn On Lynk Key then enables"
    )
    func reinstallAfterCopyFailed() async {
        let (flow, _, installer) = flow(status: .notInstalled, failure: .failed("swap errno 13"))
        flow.start()
        await flow.enable()  // "Turn On Lynk Key": the copy fails
        #expect(installer.calls == ["install"])
        #expect(flow.enableScreen == .error)
        installer.failure = nil
        await flow.reinstall()  // "Reinstall"
        #expect(installer.calls == ["install", "install"])
        #expect(flow.status == .installed(version: nil))
        #expect(flow.enableScreen == .ready)
        #expect(flow.errorDetail == nil)
        await flow.enable()  // "Turn On Lynk Key"
        #expect(installer.calls == ["install", "install", "enable"])
        #expect(flow.enableScreen == .done)
    }

    @Test(
        "registration failed with the input method on disk: Reinstall copies it again (no plain re-register) and enables nothing"
    )
    func reinstallAfterRegistrationFailed() async {
        let (flow, _, installer) = flow(
            status: .installed(version: nil), failure: .failed("TISRegisterInputSource -50"))
        flow.start()
        await flow.enable()  // "Turn On Lynk Key": registering fails
        #expect(installer.calls == ["enable"])
        #expect(flow.enableScreen == .error)
        installer.failure = nil
        await flow.reinstall()  // "Reinstall"
        #expect(installer.calls == ["enable", "install"])
        #expect(flow.enableScreen == .ready)
        #expect(!flow.status.isEnabled)
        await flow.enable()
        #expect(flow.enableScreen == .done)
    }

    @Test("Reinstall that fails again keeps the install error with the new detail")
    func reinstallFailsAgain() async {
        let (flow, _, installer) = flow(status: .notInstalled, failure: .failed("swap errno 13"))
        flow.start()
        await flow.enable()
        installer.failure = .unavailable
        await flow.reinstall()
        #expect(installer.calls == ["install", "install"])
        #expect(flow.enableScreen == .error)
        #expect(flow.errorDetail == InputMethodInstallerError.unavailable.detail)
    }

    @Test(
        "Reinstall does nothing outside the install error (before Turn On Lynk Key, waiting, not enabled, done)"
    )
    func reinstallOnlyFromError() async {
        let (flow, _, installer) = flow(status: .installed(version: nil))
        flow.start()
        await flow.reinstall()  // "Turn On Lynk Key"
        installer.enableOutcome = .notEnabled
        await flow.enable()
        #expect(flow.enableScreen == .notEnabled)
        await flow.reinstall()  // "Couldn’t Turn On Lynk Key"
        #expect(installer.calls == ["enable"])
    }

    @Test(
        "not the owner copy: Reinstall copies nothing (D37), it registers and enables the installed input method again"
    )
    func reinstallNotOwnerCopy() async {
        let (flow, _, installer) = flow(
            status: .installed(version: nil), failure: .failed("TISRegisterInputSource -50"))
        installer.ownerCopy = false
        flow.start()
        await flow.enable()
        #expect(flow.enableScreen == .error)
        installer.failure = nil
        await flow.reinstall()
        #expect(installer.calls == ["enable", "enable"])
        #expect(flow.enableScreen == .done)
    }

    @Test("an error says so; step 2 stays")
    func failure() async {
        let (flow, _, installer) = flow(status: .installed(version: nil), failure: .unavailable)
        flow.start()
        await flow.enable()
        #expect(flow.failed)
        #expect(flow.problem == .failed)
        #expect(flow.enableScreen == .error)
        // "Details" is the error's own description, not a placeholder (N5).
        #expect(flow.errorDetail == InputMethodInstallerError.unavailable.detail)
        #expect(flow.errorDetail?.contains("[") == false)
        #expect(installer.calls == ["enable"])
        #expect(flow.step == .enable)
        flow.next()
        #expect(flow.step == .enable)
    }

    @Test("other Vietnamese input sources are a soft note, not step 1")
    func otherSources() {
        let (flow, detector, _) = flow()
        detector.otherSources = ["Tiếng Việt – Telex"]
        flow.start()
        #expect(flow.step == .enable)
        #expect(flow.otherSources == ["Tiếng Việt – Telex"])
    }

    @Test("enabled screen carries the log-out hint with macOS's own menu name (D37, D38)")
    func logOutHint() {
        let names = SystemUINames(languages: ["en"], tables: [:]) { _, _ in nil }
        let line = EnableStep.logOutHintPlain(logOut: names.logOut)
        #expect(
            line
                == "If an app can’t select Lynk Key yet, log out ( › Log Out) and log back in once."
        )
        let key = "If an app can’t select Lynk Key yet, log out (%@ › %@) and log back in once."
        #expect(
            String(format: Catalog.text(key, "vi"), "", "Đăng xuất")
                == "Nếu một ứng dụng chưa chọn được Lynk Key, hãy đăng xuất ( › Đăng xuất) rồi đăng nhập lại một lần."
        )
    }

    @Test("already enabled: step 2 is done and goes straight on")
    func alreadyEnabled() async {
        let (flow, _, installer) = flow(status: .selected)
        flow.start()
        #expect(flow.step == .enable)
        #expect(flow.enableScreen == .done)
        await flow.enable()  // nothing to do
        #expect(installer.calls.isEmpty)
        flow.next()
        #expect(flow.step == .typing)
        #expect(flow.state(of: .enable) == .done)
    }

    @Test("start over resets the session; a forced step applies once")
    func restart() async {
        let (flow, _, installer) = flow([openKey], status: .installed(version: nil))
        flow.forcedStartStep = .typing
        flow.start()
        #expect(flow.step == .typing)
        flow.start()
        #expect(flow.step == .oldInputMethods)
        flow.skip()
        installer.enableOutcome = .notEnabled
        await flow.enable()
        #expect(flow.problem == .notEnabled)
        flow.start()
        #expect(flow.problem == nil)
    }

    @Test("reads the shortcut and the English layout on start")
    func readsSystem() {
        let shortcut = InputSourceShortcut(keys: ["⌃", "Space"], globeKey: false)
        let (flow, _, _) = flow(shortcut: .shortcut(shortcut))
        flow.start()
        #expect(flow.shortcut == .shortcut(shortcut))
        #expect(flow.englishLayout == "U.S.")
    }

    // MARK: Before step 1: "Move Lynk Key to %@" (D37)

    @Test(
        "not the owner copy and nothing installed: the move screen before step 1, no step started, nothing installs"
    )
    func moveToApplications() async {
        let (flow, _, installer) = flow([openKey], status: .notInstalled)
        installer.ownerCopy = false
        flow.start()
        #expect(flow.needsMoveToApplications)
        // Before step 1, even with another input method running: this copy will be quit.
        for step in OnboardingFlow.Step.allCases { #expect(flow.state(of: step) == .pending) }
        // None of the steps' actions does anything from this screen.
        let step = flow.step
        flow.skip()
        flow.next()
        await flow.enable()
        #expect(flow.step == step)
        #expect(installer.calls.isEmpty)
        #expect(flow.needsMoveToApplications)
        #expect(LaunchRouter.opensOnboarding(installer.status()))
    }

    @Test(
        "the move screen's buttons: one opens the Applications folder, one quits; nothing else happens"
    )
    func moveToApplicationsButtons() {
        final class Pressed { var folder = 0, quit = 0 }
        let pressed = Pressed()
        let installer = FakeInputMethodInstaller(.notInstalled)
        installer.ownerCopy = false
        let flow = OnboardingFlow(
            detector: FakeInputMethodDetector(), installer: installer,
            shortcut: { .unknown }, englishLayout: { nil }, openKeyboardSettings: {},
            openApplicationsFolder: { pressed.folder += 1 }, quit: { pressed.quit += 1 })
        flow.start()
        #expect(flow.needsMoveToApplications)
        flow.openApplicationsFolder()
        #expect((pressed.folder, pressed.quit) == (1, 0))
        flow.quit()
        #expect((pressed.folder, pressed.quit) == (1, 1))
        #expect(installer.calls.isEmpty)
    }

    @Test(
        "the owner copy, or a copy that finds the input method installed, never sees the move screen; a copy that is not the owner only enables"
    )
    func moveToApplicationsOnlyWhenNeeded() async {
        let (owner, _, ownerInstaller) = flow(status: .notInstalled)
        owner.start()
        #expect(!owner.needsMoveToApplications)
        await owner.enable()
        #expect(ownerInstaller.calls == ["install", "enable"])

        for status in [InputMethodStatus.installed(version: nil), .enabled, .selected, .unknown] {
            let (flow, _, installer) = flow(status: status)
            installer.ownerCopy = false
            flow.start()
            #expect(!flow.needsMoveToApplications)
        }

        // Installed by the owner copy, not enabled: step 2 enables without copying.
        let (flow, _, installer) = flow(status: .installed(version: nil))
        installer.ownerCopy = false
        flow.start()
        #expect(flow.step == .enable)
        #expect(flow.state(of: .enable) == .current)
        await flow.enable()
        #expect(installer.calls == ["enable"])
        #expect(flow.enableScreen == .done)
    }

    @Test(
        "the move screen follows the system: it goes once this copy is the owner copy or the input method got installed, and comes when the input method goes away"
    )
    func moveToApplicationsFollowsTheSystem() async {
        let (flow, _, installer) = flow([openKey], status: .notInstalled)
        installer.ownerCopy = false
        flow.start()
        #expect(flow.needsMoveToApplications)
        // The user copied this very build to Applications while it runs: the hashes match.
        installer.ownerCopy = true
        flow.refresh()
        #expect(!flow.needsMoveToApplications)
        #expect(flow.step == .oldInputMethods)
        #expect(flow.state(of: .oldInputMethods) == .current)

        // Not the owner copy, waiting for Allow, and the input method is removed meanwhile
        // (another copy uninstalled it): the wait ends, the move screen shows.
        let (waiting, _, waitingInstaller) = self.flow(status: .installed(version: nil))
        waitingInstaller.ownerCopy = false
        waitingInstaller.enableWaits = true
        waiting.start()
        let run = Task { await waiting.enable() }
        await settle { waitingInstaller.enableWaiting }
        waitingInstaller.current = .notInstalled
        waiting.refresh()
        #expect(waiting.needsMoveToApplications)
        #expect(!waiting.isWorking)
        await run.value
        #expect(waitingInstaller.calls == ["enable"])
    }

    // MARK: Installed with a wrong signature (D37 × D14; artboard OnboardingEnableError)

    @Test(
        "wrong signature, owner copy: step 2 shows the install error with the signature detail; Turn On Lynk Key replaces nothing; Reinstall installs and enables nothing, then Turn On Lynk Key shows and enables"
    )
    func tamperedAsksToReinstall() async {
        let (flow, _, installer) = flow(status: .installed(version: nil))
        installer.genuine = false
        flow.start()
        #expect(LaunchRouter.opensOnboarding(installer.status()))
        #expect(flow.step == .enable)
        #expect(flow.installedTampered)
        #expect(flow.enableScreen == .error)
        #expect(flow.errorDetail == InputMethodInstallerError.invalidSignature.detail)
        // no "Turn On Lynk Key" on this screen; a call replaces and enables nothing (D37)
        await flow.enable()
        #expect(installer.calls.isEmpty)
        #expect(flow.enableScreen == .error)
        await flow.reinstall()  // "Reinstall"
        #expect(installer.calls == ["install"])
        #expect(flow.errorDetail == nil)
        #expect(!flow.installedTampered && !flow.isReinstalling)
        #expect(flow.enableScreen == .ready)
        #expect(flow.status == .installed(version: nil))
        await flow.enable()
        #expect(installer.calls == ["install", "enable"])
        #expect(flow.enableScreen == .done)
    }

    @Test("the install error for a wrong signature follows the system on activation")
    func tamperedFollowsSystem() async {
        let (flow, _, installer) = flow([openKey], status: .installed(version: nil))
        flow.start()
        flow.skip()
        #expect(flow.enableScreen == .ready)
        // Replaced while the window was in the back.
        installer.genuine = false
        flow.refresh()
        #expect(flow.enableScreen == .error)
        // Put right outside Lynk Key: the usual screen is back.
        installer.genuine = true
        flow.refresh()
        #expect(flow.enableScreen == .ready)
        #expect(installer.calls.isEmpty)
    }

    @Test(
        "Turn On Lynk Key never enables a copy with a wrong signature: one replaced after the last check, or while waiting for Allow, leads to the install error"
    )
    func tamperedNeverEnabled() async {
        // Replaced after the screen was read: the installer refuses, the screen follows.
        let (flow, _, installer) = flow(status: .installed(version: nil))
        flow.start()
        #expect(flow.enableScreen == .ready)
        installer.genuine = false
        await flow.enable()
        #expect(installer.calls == ["enable"])
        #expect(installer.status() == .installed(version: nil))
        #expect(flow.enableScreen == .error)
        #expect(flow.problem == nil)

        // Found on activation while a wait for Allow runs: the wait is cancelled.
        let (waiting, _, waitingInstaller) = self.flow(status: .installed(version: nil))
        waiting.start()
        waitingInstaller.enableWaits = true
        let task = Task { await waiting.enable() }
        for _ in 0..<400 where !waitingInstaller.enableWaiting {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(waiting.enableScreen == .waiting)
        waitingInstaller.genuine = false
        waiting.refresh()
        #expect(waiting.enableScreen == .error)
        await task.value
        #expect(!waiting.isWorking)
        #expect(waitingInstaller.status() == .installed(version: nil))
    }

    @Test(
        "a failed Reinstall keeps the install error with the failure's detail; Reinstall again reinstalls, never enables"
    )
    func tamperedReinstallFails() async {
        let (flow, _, installer) = flow(
            status: .installed(version: nil), failure: .invalidSignature)
        installer.genuine = false
        flow.start()
        await flow.reinstall()
        #expect(flow.enableScreen == .error)
        #expect(flow.errorDetail == InputMethodInstallerError.invalidSignature.detail)
        #expect(flow.installedTampered)
        // The window coming to the front keeps the error.
        flow.refresh()
        #expect(flow.enableScreen == .error)
        installer.failure = nil
        await flow.reinstall()  // "Reinstall"
        #expect(installer.calls == ["install", "install"])
        #expect(flow.enableScreen == .ready)
        #expect(flow.errorDetail == nil)
    }

    @Test(
        "a copy that is not the owner copy does not check the signature: Turn On Lynk Key enables; an enabled Lynk Key never shows the signature error in onboarding (D37)"
    )
    func tamperedNotOwnerOrEnabled() async {
        let (flow, _, installer) = flow(status: .installed(version: nil))
        installer.genuine = false
        installer.ownerCopy = false
        flow.start()
        #expect(!flow.installedTampered)
        #expect(flow.enableScreen == .ready)
        await flow.reinstall()  // no screen leads here; nothing happens
        #expect(installer.calls.isEmpty)
        await flow.enable()
        #expect(installer.calls == ["enable"])
        #expect(flow.enableScreen == .done)

        // Already on: the Settings window's banner asks, step 2 stays done.
        let (enabled, _, enabledInstaller) = self.flow(status: .enabled)
        enabledInstaller.genuine = false
        enabled.start()
        #expect(!enabled.installedTampered)
        #expect(enabled.enableScreen == .done)
    }

    @Test("launch opens onboarding only when Lynk Key is known to be missing or off")
    func launch() {
        #expect(LaunchRouter.opensOnboarding(.notInstalled))
        #expect(LaunchRouter.opensOnboarding(.installed(version: "1.0")))
        #expect(!LaunchRouter.opensOnboarding(.enabled))
        #expect(!LaunchRouter.opensOnboarding(.selected))
        #expect(!LaunchRouter.opensOnboarding(.unknown))
    }

    @Test("known input methods: one entry per app, unique bundle IDs, quit steps name the app")
    func knownList() {
        let ids = KnownInputMethods.all.flatMap(\.bundleIDs)
        #expect(Set(ids).count == ids.count)
        // Bundle IDs from the released apps (docs/internal/research/InputMethodInstall.md section 8).
        #expect(
            Set(ids) == [
                "com.tuyenmai.openkey", "com.lamquangminh.evkey", "com.trankynam.GoTiengViet",
                "com.codetay.XKey", "com.phamhungtien.phtv", "org.gonhanh.GoNhanh",
                "com.goxkey.app",
            ])
        // XKey's IMK input method is an input source (soft note), not a conflict.
        #expect(!ids.contains("com.codetay.inputmethod.XKey"))
        for entry in KnownInputMethods.all {
            #expect(
                KnownInputMethods.quitSteps(for: entry.name).allSatisfy { $0.contains(entry.name) })
        }
        // Unverified apps get the generic steps, which name no menu item (N5).
        #expect(KnownInputMethods.quitSteps(for: "EVKey").count == 2)
    }
}
