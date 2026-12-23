import Foundation
import Testing

@testable import LynkKey

// The installer (D14, D16, D37) on fakes of every system interface: the order of the system
// calls, the read-backs and the failure paths. The file tests run in a temp folder.

@MainActor
@Suite("Input method installer")
struct InputMethodInstallerTests {
    let old = InputMethodBundleInfo(
        bundleID: imID, version: "1", shortVersion: "0.1.0", modeIDs: [modeID])

    // MARK: Status

    @Test("status: unknown without the bundle in the app, then installed, enabled, selected")
    func status() {
        let rig = Rig()
        rig.files.embedded = nil
        #expect(rig.installer.status() == .unknown)
        rig.files.embedded = old
        #expect(rig.installer.status() == .notInstalled)
        rig.files.installed = old
        rig.tis.all = FakeTextInputSources.lynkkey()
        #expect(rig.installer.status() == .installed(version: "0.1.0"))
        // Only the parent on: the mode is what the user types with.
        rig.tis.all[0].enabled = true
        #expect(rig.installer.status() == .installed(version: "0.1.0"))
        rig.tis.all[1].enabled = true
        #expect(rig.installer.status() == .enabled)
        rig.tis.currentID = modeID
        #expect(rig.installer.status() == .selected)
    }

    // MARK: Install

    @Test("install: copy, stop the old process, register, start the installed bundle")
    func install() async throws {
        let rig = Rig()
        let order = Order()
        rig.processes.order = order
        rig.tis.order = order
        rig.processes.running = true
        try await rig.installer.install()
        #expect(rig.files.log == ["copy"])
        #expect(order.log == ["requestQuit", "register", "launch"])
        #expect(rig.processes.launched == [rig.files.installedURL])
        #expect(rig.files.isInstalled)
        // Installing never enables or selects anything (N4).
        #expect(!rig.tis.log.contains { $0.hasPrefix("enable") || $0.hasPrefix("select") })
    }

    @Test("install: with no input method process running (the first install), nothing is started")
    func installNothingRunning() async throws {
        let rig = Rig()
        try await rig.installer.install()
        #expect(rig.tis.log == ["register"])
        #expect(rig.processes.log.isEmpty)
    }

    @Test("install: a failed registration throws and starts nothing")
    func installRegisterFails() async {
        let rig = Rig()
        rig.processes.running = true
        rig.tis.registerStatus = -50
        await #expect(throws: InputMethodInstallerError.failed("TISRegisterInputSource -50")) {
            try await rig.installer.install()
        }
        #expect(rig.processes.log == ["requestQuit"])
    }

    @Test(
        "install: a failed or unanswered start does not fail the install",
        arguments: [
            InputMethodLaunch.failed(code: -10810), .timedOut,
        ])
    func installLaunchFails(answer: InputMethodLaunch) async throws {
        let rig = Rig()
        rig.processes.running = true
        rig.processes.launchAnswer = answer
        try await rig.installer.install()
        #expect(rig.processes.log == ["requestQuit", "launch"])
    }

    @Test("start: a bundle open cannot find is reported as failed with open's exit status")
    func launchMissingBundle() async {
        let missing = URL(fileURLWithPath: "/nonexistent/LynkKeyInputMethod.app")
        #expect(
            await SystemInputMethodProcesses().launch(
                bundleURL: missing, bundleID: "com.waynedevvn.lynkkey.test.missing")
                == .failed(code: 1))
    }

    @Test("install: a failed copy or a bad signature stops before registering")
    func installFails() async {
        for error in [InputMethodInstallerError.invalidSignature, .failed("disk full")] {
            let rig = Rig()
            rig.files.installError = error
            await #expect(throws: error) { try await rig.installer.install() }
            #expect(rig.tis.log.isEmpty)
        }
        let rig = Rig()
        rig.files.embedded = nil
        await #expect(throws: InputMethodInstallerError.unavailable) {
            try await rig.installer.install()
        }
        #expect(rig.files.log.isEmpty)
    }

    // MARK: Enable

    /// What the caches report around one `enable`, and the calls that must follow.
    struct CacheScenario: Sendable, CustomTestStringConvertible {
        var name: String
        var cleared = InputSourceCacheCounts(removed: 4)
        var checked: InputSourceCacheCounts
        var registersAgain = false
        var testDescription: String { name }
    }

    @Test(
        "enable: clear every app's cache, register, quit System Settings, enable the parent (read back from the stored entries), check the caches; a second register only when stale caches were found; cache failures change nothing",
        arguments: [
            CacheScenario(
                name: "caches listed Lynk Key", checked: InputSourceCacheCounts(checked: 3)),
            CacheScenario(name: "no stale cache", checked: InputSourceCacheCounts(checked: 5)),
            CacheScenario(name: "nothing readable", checked: InputSourceCacheCounts()),
            CacheScenario(
                name: "stale caches",
                checked: InputSourceCacheCounts(checked: 5, stale: 2, removed: 4),
                registersAgain: true),
            CacheScenario(
                name: "caches that cannot be listed, read or removed",
                cleared: InputSourceCacheCounts(removed: 0, failed: 7),
                checked: InputSourceCacheCounts(checked: 1, stale: 1, removed: 0, failed: 3),
                registersAgain: true),
        ])
    func enable(_ scenario: CacheScenario) async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.settings.running = true
        let order = Order()
        rig.settings.order = order
        rig.tis.order = order
        rig.caches.order = order
        rig.caches.cleared = scenario.cleared
        rig.caches.checked = scenario.checked
        rig.tis.storedAfterReads = 3
        #expect(try await rig.installer.enable() == .enabled)
        #expect(
            order.log == ["clearCaches", "register", "terminate", "enable \(imID)", "checkCaches"]
                + (scenario.registersAgain ? ["register"] : []))
        // System Settings' cache is one of the apps' caches: no separate clear.
        #expect(rig.settings.log == ["terminate"])
        #expect(!rig.settings.running)
        // The check looks for the installed bundle's folder and file name.
        #expect(rig.caches.markers == ["Input Methods/LynkKeyInputMethod.app"])
        #expect(rig.tis.currentID == nil)  // never selected (N4)
    }

    @Test("enable: TIS says enabled but nothing is stored → not enabled, status not enabled")
    func tisFlagIsNotEnough() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.tis.stored = []
        rig.installer.enableTimeout = .seconds(1)
        #expect(rig.installer.status() == .installed(version: "0.1.0"))
        rig.tis.enableTakesEffect = false
        #expect(try await rig.installer.enable() == .notEnabled)
        #expect(rig.installer.status() == .installed(version: "0.1.0"))
        // A stored mode is what makes it enabled, whatever TIS lists.
        rig.tis.all[1].enabled = false
        rig.tis.stored = [imID, modeID]
        #expect(rig.installer.status() == .enabled)
    }

    @Test(
        "enable: noErr but nothing stored before the deadline is not enabled, never success; no check, no second register"
    )
    func enableReturnsOkButStillOff() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.caches.cleared = InputSourceCacheCounts(failed: 7)
        rig.tis.enableTakesEffect = false
        rig.tis.enableStatus = noErr
        rig.installer.enableTimeout = .seconds(1)
        #expect(try await rig.installer.enable() == .notEnabled)
        #expect(rig.installer.status() == .installed(version: "0.1.0"))
        #expect(rig.caches.log == ["clearCaches"])
        #expect(rig.tis.log == ["register", "enable \(imID)"])
    }

    @Test("enable: stored during the wait (the user clicked Allow) counts")
    func enableLate() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.tis.enableTakesEffect = false
        rig.tis.storedAfterReads = 40
        #expect(try await rig.installer.enable() == .enabled)
    }

    @Test(
        "enable: System Settings not running → nothing to quit; one that will not quit does not stop it"
    )
    func enableSettings() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.tis.storedAfterReads = 1
        _ = try await rig.installer.enable()
        #expect(rig.settings.log.isEmpty)

        let stuck = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        stuck.settings.running = true
        stuck.settings.honoursTerminate = false
        stuck.tis.storedAfterReads = 1
        #expect(try await stuck.installer.enable() == .enabled)
        // Before the question, and once it is answered.
        #expect(stuck.settings.log == ["terminate", "terminate"])
        #expect(stuck.cameBack.value == 1)
        #expect(stuck.tis.log.last == "enable \(imID)")
    }

    @Test(
        "enable: not listed in TIS after registering → report a logout (D37), nothing else touched")
    func enableNotListed() async throws {
        let rig = Rig(installed: old)
        #expect(try await rig.installer.enable() == .notListed)
        #expect(rig.tis.log == ["register"])
        #expect(rig.settings.log.isEmpty)
        // The caches went before the register; no check, Lynk Key is not enabled.
        #expect(rig.caches.log == ["clearCaches"])
        // Registering makes it appear (same session, same ID): enabled normally.
        let again = Rig(installed: old)
        again.tis.registerAdds = FakeTextInputSources.lynkkey()
        again.tis.storedAfterReads = 1
        #expect(try await again.installer.enable() == .enabled)
        #expect(again.tis.log == ["register", "enable \(imID)"])
    }

    @Test(
        "enable: already stored as enabled → caches cleared before register and checked, no System Settings, no enable call; stale caches → one more register",
        arguments: [false, true])
    func enableAlreadyOn(stale: Bool) async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.settings.running = true
        let order = Order()
        rig.tis.order = order
        rig.caches.order = order
        if stale { rig.caches.checked = InputSourceCacheCounts(checked: 2, stale: 1, removed: 2) }
        #expect(try await rig.installer.enable() == .enabled)
        #expect(
            order.log == ["clearCaches", "register", "checkCaches"] + (stale ? ["register"] : []))
        #expect(rig.settings.log.isEmpty)
    }

    @Test("enable: with only Vietnamese on, English is turned on too, and only once")
    func enableEnglish() async throws {
        let english = imID + ".en"
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.files.embedded = InputMethodBundleInfo(
            bundleID: imID, version: "2", shortVersion: "0.2.0", modeIDs: [modeID, english])
        rig.tis.all.append(
            .init(
                entry: InputSourceEntry(
                    id: english, bundleID: imID, isMode: true, name: "Lynk – Tiếng Anh"),
                enabled: false))
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.tis.log == ["register", "enable \(english)"])
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.tis.log.filter { $0 == "enable \(english)" }.count == 1)
    }

    @Test("enable: macOS stores the input method without Vietnamese → that mode is asked for too")
    func enableModeLeftOut() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.settings.running = true
        rig.tis.enableCascadesToMode = false
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.tis.log == ["register", "enable \(imID)", "enable \(modeID)"])
    }

    @Test("enable: the input method is on without Vietnamese → only that mode is asked for")
    func enableModeOnly() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.tis.all[0].enabled = true
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.tis.log == ["register", "enable \(modeID)"])
    }

    @Test("enable: a mode left behind by an uninstall → Vietnamese is asked for, and only once")
    func enableBesideAnEntryLeftBehind() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.tis.leftBehind = [imID + ".en"]
        rig.tis.storesParentWithMode = true
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.tis.log == ["register", "enable \(modeID)"])
    }

    @Test("enable: when that stores the mode alone, the input method is asked for as well")
    func enableParentAfterMode() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.tis.leftBehind = [imID + ".en"]
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.tis.log == ["register", "enable \(modeID)", "enable \(imID)"])
    }

    @Test("enable: not installed throws; nothing touched")
    func enableNotInstalled() async {
        let rig = Rig()
        await #expect(throws: InputMethodInstallerError.failed("not installed")) {
            try await rig.installer.enable()
        }
        #expect(rig.tis.log.isEmpty)
        #expect(rig.caches.log.isEmpty)
    }

    @Test(
        "enable: cancelling during the wait throws CancellationError and reports nothing (Try Again)"
    )
    func enableCancelled() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.tis.enableTakesEffect = false
        let task = Task { try await rig.installer.enable() }
        await Task.yield()
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        // The user's pending Allow is not touched; a new run asks again.
        let again = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        #expect(try await again.installer.enable() == .enabled)
    }

    // MARK: Reconcile (D37): the launch rule and `LynkKey --reconcile-input-method`

    @Test(
        "reconcile: the owner copy replaces an installed input method whose code differs: copy, stop the old process, register, start the installed bundle; enabled state kept; build numbers are not compared",
        arguments: ["1", "2", "10"])
    func reconcileReplaces(installedVersion: String) async throws {
        let installed = InputMethodBundleInfo(
            bundleID: imID, version: installedVersion, shortVersion: nil, modeIDs: [modeID])
        let rig = Rig(installed: installed, sources: FakeTextInputSources.lynkkey(enabled: true))
        let order = Order()
        rig.processes.order = order
        rig.tis.order = order
        rig.tis.currentID = modeID
        rig.processes.running = true
        #expect(try await rig.installer.reconcile() == .replaced)
        #expect(rig.files.log == ["copy"])
        #expect(order.log == ["requestQuit", "register", "launch"])
        #expect(rig.processes.launched == [rig.files.installedURL])
        // Neither enabled nor selected changes.
        #expect(rig.installer.status() == .selected)
        // A second run finds nothing to do.
        #expect(try await rig.installer.reconcile() == .alreadyCurrent)
        #expect(rig.files.log == ["copy"])
    }

    @Test(
        "reconcile: an input method that ignores the request is ended after the timeout, then the installed bundle starts"
    )
    func reconcileForceQuit() async throws {
        let rig = Rig(installed: old)
        rig.processes.running = true
        rig.processes.honoursQuit = false
        #expect(try await rig.installer.reconcile() == .replaced)
        #expect(rig.processes.log == ["requestQuit", "forceQuit", "launch"])
        #expect(!rig.processes.running)
    }

    @Test(
        "reconcile: no input method process running → replaced and registered, nothing started (macOS starts it when a client needs it)"
    )
    func reconcileNothingRunning() async throws {
        let rig = Rig(installed: old)
        #expect(try await rig.installer.reconcile() == .replaced)
        #expect(rig.tis.log == ["register"])
        #expect(rig.processes.log.isEmpty)
    }

    @Test("reconcile: an old process that outlives the forced quit is not started again")
    func reconcileStillRunning() async throws {
        let rig = Rig(installed: old)
        rig.processes.running = true
        rig.processes.honoursQuit = false
        rig.processes.survivesForceQuit = true
        #expect(try await rig.installer.reconcile() == .replaced)
        #expect(rig.processes.log == ["requestQuit", "forceQuit"])
    }

    @Test("reconcile: a failed start still reports replaced")
    func reconcileLaunchFails() async throws {
        let rig = Rig(installed: old)
        rig.processes.running = true
        rig.processes.launchAnswer = .failed(code: -10810)
        #expect(try await rig.installer.reconcile() == .replaced)
        #expect(rig.processes.log == ["requestQuit", "launch"])
    }

    @Test(
        "reconcile: same code, nothing installed, another bundle ID, an unreadable bundle → untouched, nothing started even while the input method runs"
    )
    func reconcileLeavesAlone() async throws {
        // An older build number with the same code is not replaced: versions are not compared.
        let same = Rig(installed: old)
        same.files.matches = true
        same.processes.running = true
        #expect(try await same.installer.reconcile() == .alreadyCurrent)
        let none = Rig()
        #expect(try await none.installer.reconcile() == .notInstalled)
        let other = Rig(
            installed: InputMethodBundleInfo(
                bundleID: "com.example.other", version: "1", shortVersion: nil, modeIDs: []))
        #expect(try await other.installer.reconcile() == .skipped("bundle ID com.example.other"))
        for rig in [same, none, other] {
            #expect(rig.files.log.isEmpty && rig.tis.log.isEmpty && rig.processes.log.isEmpty)
        }
    }

    @Test(
        "reconcile: a wrong signature or another team is never replaced, even when the code differs (the banner asks)"
    )
    func reconcileBadSignature() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.files.genuine = false
        rig.processes.running = true
        #expect(try await rig.installer.reconcile() == .badSignature)
        #expect(rig.files.log.isEmpty && rig.tis.log.isEmpty && rig.processes.log.isEmpty)
        #expect(!rig.installer.installedIsGenuine())
        // The user's "Reinstall" installs.
        try await rig.installer.install()
        #expect(rig.files.log == ["copy"])
        #expect(try await rig.installer.reconcile() == .alreadyCurrent)
    }

    @Test(
        "reconcile: the installed bundle removed by another process after the checks (uninstall, D16) is not installed again: nothing stopped, nothing registered"
    )
    func reconcileGoneMeanwhile() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.files.goneDuringReplace = true
        rig.processes.running = true
        #expect(try await rig.installer.reconcile() == .notInstalled)
        #expect(!rig.files.isInstalled)
        #expect(rig.tis.log.isEmpty && rig.processes.log.isEmpty)
        // The user's own install still installs anew.
        try await rig.installer.install()
        #expect(rig.files.isInstalled)
    }

    @Test(
        "enable: the owner copy never turns on an installed input method with a wrong signature: needsReinstall, nothing cleared, registered or enabled; after Reinstall it enables (D37)"
    )
    func enableRefusesBadSignature() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.files.genuine = false
        rig.settings.running = true
        #expect(try await rig.installer.enable() == .needsReinstall)
        #expect(
            rig.tis.log.isEmpty && rig.caches.log.isEmpty && rig.settings.log.isEmpty
                && rig.files.log.isEmpty)
        #expect(rig.installer.status() == .installed(version: "0.1.0"))
        try await rig.installer.install()
        #expect(try await rig.installer.enable() == .enabled)
    }

    @Test(
        "enable: a copy that is not the owner copy does not check the signature and enables (D37)")
    func enableNotOwnerDoesNotCheck() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        rig.files.genuine = false
        rig.owner.runningCopyIsOwner = false
        #expect(try await rig.installer.enable() == .enabled)
        #expect(rig.files.log.isEmpty)
    }

    @Test("reconcile: a copy that is not the owner copy does nothing, whatever is installed")
    func reconcileNotOwner() async throws {
        let differs = Rig(installed: old)
        let bad = Rig(installed: old)
        bad.files.genuine = false
        let none = Rig()
        let noBundle = Rig(installed: old)
        noBundle.files.embedded = nil
        for rig in [differs, bad, none, noBundle] {
            rig.owner.runningCopyIsOwner = false
            rig.processes.running = true
            #expect(try await rig.installer.reconcile() == .notOwnerCopy)
            #expect(rig.files.log.isEmpty && rig.tis.log.isEmpty && rig.processes.log.isEmpty)
        }
    }

    @Test(
        "reconcile: the owner copy without an input method inside, or a failed copy, is an error; nothing registered"
    )
    func reconcileFails() async {
        let noBundle = Rig(installed: old)
        noBundle.files.embedded = nil
        await #expect(throws: InputMethodInstallerError.unavailable) {
            try await noBundle.installer.reconcile()
        }
        let failing = Rig(installed: old)
        failing.files.installError = .invalidSignature
        await #expect(throws: InputMethodInstallerError.invalidSignature) {
            try await failing.installer.reconcile()
        }
        #expect(failing.tis.log.isEmpty && failing.processes.log.isEmpty)
    }

    @Test(
        "a copy that is not the owner copy never copies the input method: install throws, nothing touched; enable and uninstall still work"
    )
    func notOwnerNeverCopies() async throws {
        let rig = Rig()
        rig.owner.runningCopyIsOwner = false
        #expect(!rig.installer.isOwnerCopy)
        await #expect(throws: InputMethodInstallerError.notOwnerCopy) {
            try await rig.installer.install()
        }
        #expect(rig.files.log.isEmpty && rig.tis.log.isEmpty)

        // Installed by the owner copy: this copy enables it ("Turn On Again") without copying.
        let installed = Rig(installed: old, sources: FakeTextInputSources.lynkkey())
        installed.owner.runningCopyIsOwner = false
        #expect(try await installed.installer.enable() == .enabled)
        #expect(installed.files.log.isEmpty)
        // And removes it once the user took it out of the input sources.
        installed.tis.userRemovesLynkKey()
        let report = try await installed.installer.finishUninstall(deleteSettings: false)
        #expect(report.movedToTrash)
        #expect(installed.files.log == ["trash"])
    }

    // MARK: Uninstall (D16): prepare, wait for the user, finish

    @Test(
        "prepare: opens the Input Sources list and touches nothing else, whether or not Lynk Key is selected"
    )
    func prepare() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.tis.currentID = modeID
        try await rig.installer.prepareUninstall()
        #expect(rig.keyboardOpened.value == 1)
        // No keyboard is selected for the user: "–" works for the selected source, and macOS picks one itself.
        #expect(rig.tis.log.isEmpty)
        #expect(rig.tis.currentID == modeID)
        #expect(rig.files.log.isEmpty)
        #expect(rig.processes.log.isEmpty)
        #expect(rig.counter.value == 0)
    }

    @Test("isListedInInputSources: reads the stored entries; true when it cannot tell")
    func isListed() {
        let listed = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        #expect(listed.installer.isListedInInputSources())
        let notListed = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: false))
        #expect(!notListed.installer.isListedInInputSources())
        listed.files.embedded = nil
        #expect(listed.installer.isListedInInputSources())
    }

    @Test("prepare: nothing to uninstall without the bundle inside the app")
    func prepareUnavailable() async {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.files.embedded = nil
        await #expect(throws: InputMethodInstallerError.unavailable) {
            try await rig.installer.prepareUninstall()
        }
        #expect(rig.keyboardOpened.value == 0)
    }

    @Test(
        "wait: returns once the user removed Lynk Key from the input sources; it never disables anything itself"
    )
    func waitUntilRemoved() async throws {
        let rig = Rig(
            installed: old, sources: FakeTextInputSources.lynkkey(enabled: true),
            removedByUserAfterPauses: 3)
        try await rig.installer.waitUntilRemovedFromInputSources()
        #expect(rig.pauses.value == 3)
        #expect(rig.tis.log.isEmpty)
        #expect(rig.files.log.isEmpty)
        // Already gone: no wait.
        try await rig.installer.waitUntilRemovedFromInputSources()
        #expect(rig.pauses.value == 3)
    }

    @Test("wait: cancelling ends the wait and removes nothing (Cancel Uninstall)")
    func waitCancelled() async {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        let task = Task { try await rig.installer.waitUntilRemovedFromInputSources() }
        await Task.yield()
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(rig.files.log.isEmpty)
        #expect(rig.counter.value == 0)
        #expect(rig.installer.status() == .enabled)
    }

    @Test(
        "finish: refuses while Lynk Key is still in the stored input sources; nothing stopped, trashed or deleted"
    )
    func finishWhileStored() async {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.processes.running = true
        await #expect(throws: InputMethodInstallerError.stillListed) {
            _ = try await rig.installer.finishUninstall(deleteSettings: true)
        }
        #expect(rig.files.log.isEmpty)
        #expect(rig.processes.log.isEmpty)
        #expect(rig.settings.log.isEmpty)
        #expect(rig.counter.value == 0)
    }

    @Test("finish: a mode left behind, which nobody can remove, does not stop it")
    func finishBesideAnEntryLeftBehind() async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.tis.stored = [modeID]
        #expect(try await rig.installer.finishUninstall(deleteSettings: false).movedToTrash)
    }

    @Test(
        "finish: once removed → stop the input method and never start it again, Trash; data deleted only when the box is ticked",
        arguments: [false, true])
    func finish(deleteSettings: Bool) async throws {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.processes.running = true
        rig.tis.userRemovesLynkKey()
        let report = try await rig.installer.finishUninstall(deleteSettings: deleteSettings)
        #expect(rig.processes.log == ["requestQuit"])
        #expect(rig.files.log == ["trash"])
        // The cache goes after the bundle, so the "+" list drops the row without a name.
        // Only System Settings' cache: the apps' caches are left alone on uninstall.
        #expect(rig.settings.log == ["clearCache"])
        #expect(rig.caches.log.isEmpty)
        #expect(
            report
                == UninstallReport(
                    movedToTrash: true, stillEnabled: false, dataDeleted: deleteSettings))
        #expect(rig.counter.value == (deleteSettings ? 1 : 0))
        #expect(rig.installer.status() == .notInstalled)
        // TIS is not asked to disable anything.
        #expect(!rig.tis.log.contains { $0.hasPrefix("disable") })
    }

    @Test("finish: a failed trash throws and deletes no data")
    func finishTrashFails() async {
        let rig = Rig(installed: old, sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.tis.userRemovesLynkKey()
        rig.files.trashError = .failed("trash")
        await #expect(throws: InputMethodInstallerError.failed("trash")) {
            _ = try await rig.installer.finishUninstall(deleteSettings: true)
        }
        #expect(rig.counter.value == 0)
    }

    @Test("finish: not installed (only listed before) still reports")
    func finishNotInstalled() async throws {
        let rig = Rig(sources: FakeTextInputSources.lynkkey(enabled: true))
        rig.tis.userRemovesLynkKey()
        let report = try await rig.installer.finishUninstall(deleteSettings: false)
        #expect(rig.files.log.isEmpty)
        #expect(!report.movedToTrash)
        #expect(!report.stillEnabled)
    }

    // MARK: Input source caches (temp folder)

    @Test(
        "caches: every subfolder's IntlDataCache.le* goes; the root, other files and links stay; an unlistable folder fails"
    )
    func cachesClearAll() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-caches-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let le = UserInputSourceCaches.prefix
        let kbdx = UserInputSourceCaches.index
        func write(_ path: String, _ text: String = "x") throws {
            let url = root.appendingPathComponent(path)
            try fm.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        try write(le)
        try write(kbdx)  // shared cache: untouched
        try write("com.apple.Keyboard-Settings.extension/\(le)")
        try write("com.apple.Keyboard-Settings.extension/\(kbdx)")
        try write("ru.keepcoder.Telegram/\(le)")
        try write("ru.keepcoder.Telegram/\(kbdx)")
        try write("ru.keepcoder.Telegram/other.db")
        try write("com.example.empty/other.db")
        let outside = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-caches-outside-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: outside) }
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: outside.appendingPathComponent(le))
        try fm.createSymbolicLink(
            at: root.appendingPathComponent("link"), withDestinationURL: outside)
        let locked = root.appendingPathComponent("com.example.locked")
        try fm.createDirectory(at: locked, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: locked.appendingPathComponent(le))
        #expect(chmod(locked.path, 0) == 0)
        defer { chmod(locked.path, 0o755) }

        let counts = UserInputSourceCaches(root: root).clearAll()
        #expect(counts == InputSourceCacheCounts(removed: 4, failed: 1))
        #expect(fm.fileExists(atPath: root.appendingPathComponent(le).path))
        #expect(fm.fileExists(atPath: root.appendingPathComponent(kbdx).path))
        #expect(
            try fm.contentsOfDirectory(
                atPath: root.appendingPathComponent("com.apple.Keyboard-Settings.extension").path
            ).isEmpty)
        #expect(
            try fm.contentsOfDirectory(
                atPath: root.appendingPathComponent("ru.keepcoder.Telegram").path) == ["other.db"])
        #expect(
            try fm.contentsOfDirectory(
                atPath: root.appendingPathComponent("com.example.empty").path) == ["other.db"])
        #expect(fm.fileExists(atPath: outside.appendingPathComponent(le).path))  // not followed

        // No cache folder known, or none there: nothing done, nothing thrown.
        #expect(UserInputSourceCaches(root: nil).clearAll() == InputSourceCacheCounts())
        #expect(
            UserInputSourceCaches(root: root.appendingPathComponent("missing")).clearAll()
                == InputSourceCacheCounts())
    }

    @Test(
        "caches: the check deletes only caches whose index lacks the bundle path; unreadable ones are skipped"
    )
    func cachesRemoveStale() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-caches-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let le = UserInputSourceCaches.prefix
        let kbdx = UserInputSourceCaches.index
        let marker = "Input Methods/LynkKeyInputMethod.app"
        func write(_ path: String, _ text: String) throws {
            let url = root.appendingPathComponent(path)
            try fm.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        try write(kbdx, "\u{0}old")  // shared cache: never read
        try write("fresh/\(le)", "x")
        try write("fresh/\(kbdx)", "\u{0}\u{1}/Users/u/Library/\(marker)/Contents\u{0}")
        try write("stale/\(le)", "x")
        try write("stale/\(kbdx)", "\u{0}/Users/u/Library/Input Methods/LynkKeyProbeA1.app\u{0}")
        try write("staleIndexOnly/\(kbdx)", "nothing")
        try write("noIndex/\(le)", "x")
        try write("unreadable/\(le)", "x")
        try write("unreadable/\(kbdx)", "nothing")
        let unreadable = root.appendingPathComponent("unreadable/\(kbdx)")
        #expect(chmod(unreadable.path, 0) == 0)
        defer { chmod(unreadable.path, 0o644) }

        let counts = UserInputSourceCaches(root: root).removeCaches(notMentioning: marker)
        #expect(counts == InputSourceCacheCounts(checked: 3, stale: 2, removed: 3, failed: 0))
        #expect(
            try fm.contentsOfDirectory(atPath: root.appendingPathComponent("fresh").path).sorted()
                == [le, kbdx])
        #expect(
            try fm.contentsOfDirectory(atPath: root.appendingPathComponent("stale").path).isEmpty)
        #expect(
            try fm.contentsOfDirectory(atPath: root.appendingPathComponent("staleIndexOnly").path)
                .isEmpty)
        #expect(
            try fm.contentsOfDirectory(atPath: root.appendingPathComponent("noIndex").path) == [le])
        #expect(
            try fm.contentsOfDirectory(atPath: root.appendingPathComponent("unreadable").path)
                .sorted() == [le, kbdx])
        #expect(fm.fileExists(atPath: root.appendingPathComponent(kbdx).path))
    }

    // MARK: Files (temp folder)

    @Test("files: staged copy swapped in, quarantine cleared, old bundle gone, no staging left")
    func files() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-installer-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func makeBundle(_ url: URL, version: String, marker: String) throws {
            let contents = url.appendingPathComponent("Contents")
            try fm.createDirectory(
                at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
            let info: [String: Any] = [
                "CFBundleIdentifier": imID, "CFBundleVersion": version,
                "CFBundleShortVersionString": "0.\(version).0",
                "ComponentInputModeDict": ["tsInputModeListKey": [modeID: [:]]],
            ]
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
                .write(to: contents.appendingPathComponent("Info.plist"))
            try Data(marker.utf8).write(
                to: contents.appendingPathComponent("MacOS/LynkKeyInputMethod"))
        }
        let embedded = root.appendingPathComponent("App/LynkKeyInputMethod.app")
        try makeBundle(embedded, version: "2", marker: "new")
        let quarantine = "0081;00000000;Safari;"
        #expect(
            setxattr(
                embedded.appendingPathComponent("Contents/MacOS/LynkKeyInputMethod").path,
                Quarantine.attribute,
                quarantine, quarantine.utf8.count, 0, 0) == 0)
        let dir = root.appendingPathComponent("Input Methods")
        var verified: [URL] = []
        var trashed: [URL] = []
        var files = InputMethodBundleFiles(embeddedURL: embedded, directory: dir)
        files.verifySignature = {
            verified.append($0)
            return true
        }
        files.trash = {
            trashed.append($0)
            try fm.removeItem(at: $0)
        }

        #expect(!files.isInstalled)
        #expect(files.embedded?.vietnameseModeID == modeID)
        try files.installEmbedded()  // first install: creates the folder
        #expect(files.installed?.version == "2")

        try makeBundle(files.installedURL, version: "1", marker: "old")  // an older one is there
        #expect(files.installed?.version == "1")
        try files.installEmbedded()
        #expect(files.installed?.version == "2")  // read fresh, not from a Bundle cache
        let binary = files.installedURL.appendingPathComponent("Contents/MacOS/LynkKeyInputMethod")
        #expect(String(decoding: try Data(contentsOf: binary), as: UTF8.self) == "new")
        #expect(!Quarantine.isSet(binary))
        // the app's copy untouched
        #expect(
            Quarantine.isSet(embedded.appendingPathComponent("Contents/MacOS/LynkKeyInputMethod")))
        #expect(try fm.contentsOfDirectory(atPath: dir.path) == ["LynkKeyInputMethod.app"])
        // The staged copy was checked, not the app's.
        #expect(
            verified.count == 2
                && verified.allSatisfy {
                    $0.lastPathComponent.hasPrefix(".LynkKeyInputMethod-staging-")
                })

        // A bad signature leaves the installed bundle as it was.
        files.verifySignature = { _ in false }
        #expect(throws: InputMethodInstallerError.invalidSignature) { try files.installEmbedded() }
        #expect(files.installed?.version == "2")
        #expect(try fm.contentsOfDirectory(atPath: dir.path) == ["LynkKeyInputMethod.app"])

        try files.moveInstalledToTrash()
        #expect(trashed.map(\.path) == [files.installedURL.path])
        #expect(!files.isInstalled)

        // No bundle inside the app.
        let missing = InputMethodBundleFiles(
            embeddedURL: root.appendingPathComponent("nope.app"), directory: dir)
        #expect(missing.embedded == nil)
        #expect(throws: InputMethodInstallerError.unavailable) { try missing.installEmbedded() }
        #expect(throws: InputMethodInstallerError.unavailable) {
            try missing.replaceInstalledWithEmbedded()
        }
    }

    @Test(
        "files: the swap-only path (reconcile) replaces a bundle that is there and never installs anew: nothing installed, or removed while the copy is staged → false, nothing installed, no staging left, no folder made"
    )
    func filesSwapOnly() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-installer-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func makeBundle(_ url: URL, version: String) throws {
            let contents = url.appendingPathComponent("Contents")
            try fm.createDirectory(
                at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
            let info: [String: Any] = ["CFBundleIdentifier": imID, "CFBundleVersion": version]
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
                .write(to: contents.appendingPathComponent("Info.plist"))
            try Data(version.utf8).write(
                to: contents.appendingPathComponent("MacOS/LynkKeyInputMethod"))
        }
        let embedded = root.appendingPathComponent("App/LynkKeyInputMethod.app")
        try makeBundle(embedded, version: "2")
        let dir = root.appendingPathComponent("Input Methods")
        var files = InputMethodBundleFiles(embeddedURL: embedded, directory: dir)
        var staged = 0
        files.verifySignature = { _ in
            staged += 1
            return true
        }

        // Nothing installed: nothing staged, the folder is not even made.
        #expect(try files.replaceInstalledWithEmbedded() == false)
        #expect(staged == 0)
        #expect(!fm.fileExists(atPath: dir.path))

        // An installed bundle is swapped for the embedded one.
        try makeBundle(files.installedURL, version: "1")
        #expect(try files.replaceInstalledWithEmbedded())
        #expect(files.installed?.version == "2")
        #expect(try fm.contentsOfDirectory(atPath: dir.path) == ["LynkKeyInputMethod.app"])

        // Another process removes the installed bundle after the copy was staged and
        // before the rename (the signature check runs in between): not installed again.
        try makeBundle(files.installedURL, version: "1")
        let installedURL = files.installedURL
        var stagedNames: [String] = []
        files.verifySignature = { url in
            stagedNames.append(url.lastPathComponent)
            try? fm.removeItem(at: installedURL)
            return true
        }
        #expect(try files.replaceInstalledWithEmbedded() == false)
        #expect(stagedNames.count == 1)
        #expect(!files.isInstalled)
        #expect(try fm.contentsOfDirectory(atPath: dir.path).isEmpty)

        // The user's install in the same race still installs.
        try makeBundle(files.installedURL, version: "1")
        try files.installEmbedded()
        #expect(files.installed?.version == "2")
        #expect(try fm.contentsOfDirectory(atPath: dir.path) == ["LynkKeyInputMethod.app"])
    }

    @Test("files: the staged copy and the installed copy go through the same signature check (D37)")
    func filesCheckStagedAndInstalledAlike() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-installer-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let embedded = root.appendingPathComponent("App/LynkKeyInputMethod.app")
        let contents = embedded.appendingPathComponent("Contents")
        try fm.createDirectory(
            at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": imID], format: .xml, options: 0
        )
        .write(to: contents.appendingPathComponent("Info.plist"))
        var files = InputMethodBundleFiles(
            embeddedURL: embedded, directory: root.appendingPathComponent("Input Methods"))
        var checked: [URL] = []
        files.verifySignature = {
            checked.append($0)
            return true
        }

        try files.installEmbedded()
        #expect(
            checked.count == 1
                && checked[0].lastPathComponent.hasPrefix(".LynkKeyInputMethod-staging-")
        )
        #expect(files.installedIsGenuine)
        #expect(checked.count == 2 && checked[1].path == files.installedURL.path)
    }
}

struct StoredInputSourcesTests {
    private let id = "com.example.im"

    private func entry(_ mode: String? = nil, of bundleID: String = "com.example.im") -> [String:
        Any]
    {
        var entry = ["Bundle ID": bundleID]
        if let mode { entry["Input Mode"] = mode }
        return entry
    }

    @Test func modesCountWhileTheInputMethodItselfIsListed() {
        let entries = [entry(), entry("com.example.im.vi"), entry("other.vi", of: "other")]
        #expect(
            SystemTextInputSources.enabledIDs(of: id, in: entries) == [id, "com.example.im.vi"])
    }

    /// What "–" on the Vietnamese mode leaves while the English one is on as well.
    @Test func aModeLeftBehindWithoutTheInputMethodIsNotEnabled() {
        #expect(
            SystemTextInputSources.enabledIDs(of: id, in: [entry("com.example.im.en")]).isEmpty)
    }
}
