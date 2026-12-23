import AppKit
import LynkKeyShared
import os

// The refine helper: runs the AI tools for the input method, which never goes online (N2). It has no
// window, and quits when it has not been asked for a while.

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
withExtendedLifetime(controller) { application.run() }
