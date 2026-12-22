import AppKit
import DauShared
import os

// The refine helper: started by the input method when the user asks, gone once its panel closes.

let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DauRefine", category: "refine")
let application = NSApplication.shared
application.setActivationPolicy(.accessory)

#if DEBUG
    RefineCapture.runIfRequested()
#endif

guard let appGroup = SettingsStore.appGroupIdentifier() else {
    logger.fault("event=refine-no-app-group")
    exit(1)
}
guard let controller = RefineController(appGroup: appGroup) else {
    logger.notice("event=refine-already-running")
    exit(0)
}
withExtendedLifetime(controller) { application.run() }
