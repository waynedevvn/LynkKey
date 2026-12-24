import AppKit
import LynkKeyShared
import os

// The refine helper: asks the AI for the input method, which never goes online (N2), and alone
// holds the keys of the AI services. It has no window, and quits when it has not been asked for a while.

AIServiceCommand.runIfRequested()
Permission.runIfRequested()
#if DEBUG
    TryJobsCommand.runIfRequested()
    TryReadCommand.runIfRequested()
    ReadingCapture.runIfRequested()
#endif

let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LynkKeyRefine", category: "refine")
let application = NSApplication.shared
application.setActivationPolicy(.prohibited)

guard let appGroup = SettingsStore.appGroupIdentifier() else {
    logger.fault("event=refine-no-app-group")
    exit(1)
}
guard let controller = RefineController(appGroup: appGroup) else {
    logger.notice("event=refine-already-running")
    exit(0)
}
// A new version is being installed, or Lynk Key is being removed: the next request starts the helper
// that is there then.
let inputMethod = (Bundle.main.bundleIdentifier ?? "")
    .replacingOccurrences(of: ".refine", with: ".inputmethod.LynkKey")
let quits = InputMethodLifecycle.observeQuitRequests(inputMethodBundleID: inputMethod, on: .main) {
    exit(0)
}
withExtendedLifetime((controller, quits)) { application.run() }
