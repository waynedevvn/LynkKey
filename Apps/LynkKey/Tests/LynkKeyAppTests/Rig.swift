import Foundation
import Testing

@testable import LynkKey

@MainActor
struct Rig {
    let files = FakeFiles()
    let owner = FakeOwner()
    let tis = FakeTextInputSources()
    let processes = FakeProcesses()
    let settings = FakeSettings()
    let caches = FakeCaches()
    let installer: SystemInputMethodInstaller

    init(
        installed: InputMethodBundleInfo? = nil, sources: [FakeTextInputSources.Source] = [],
        removedByUserAfterPauses: Int? = nil
    ) {
        files.installed = installed
        tis.all = sources + [FakeTextInputSources.us]
        let counter = Counter()
        let keyboardOpened = Counter()
        let pauses = Counter()
        self.counter = counter
        self.keyboardOpened = keyboardOpened
        self.pauses = pauses
        let cameBack = Counter()
        self.cameBack = cameBack
        let tis = self.tis
        installer = SystemInputMethodInstaller(
            files: files, owner: owner, sources: tis, processes: processes,
            settings: settings, caches: caches,
            deleteSharedData: {
                counter.value += 1
                return true
            },
            comeBack: { cameBack.value += 1 },
            openInputSources: { keyboardOpened.value += 1 },
            // Yields, so a loop that waits can be cancelled.
            pause: { _ in
                pauses.value += 1
                if pauses.value == removedByUserAfterPauses { tis.userRemovesLynkKey() }
                await Task.yield()
            })
    }

    let counter: Counter
    /// How many times Keyboard settings were opened.
    let keyboardOpened: Counter
    /// How many times Lynk Key put itself in front.
    let cameBack: Counter
    /// How many times the installer paused (polled).
    let pauses: Counter
    @MainActor final class Counter { var value = 0 }
}
