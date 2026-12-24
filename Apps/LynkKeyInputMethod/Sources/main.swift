import AppKit
import InputMethodKit
import LynkKeyInputMethodCore
import LynkKeyShared
import os

// Entry point of the input method process.
// IMKServer registers the Mach connection named in Info.plist (InputMethodConnectionName);
// the system then instantiates LynkKeyInputController (InputMethodServerControllerClass) per client.

#if DEBUG
    PanelCapture.runIfRequested()
#endif

let logger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod", category: "server")

guard
    let connectionName = Bundle.main.object(forInfoDictionaryKey: "InputMethodConnectionName")
        as? String,
    !connectionName.isEmpty
else {
    logger.fault("InputMethodConnectionName missing from Info.plist")
    exit(1)
}

let server = IMKServer(name: connectionName, bundleIdentifier: Bundle.main.bundleIdentifier)
if server == nil {
    // No client can reach this process, so Lynk Key types nothing.
    logger.fault("event=server-nil")
}
if Bundle.main.bundleIdentifier == nil {
    // The fallback ID makes every input source notification end the word, and quit
    // requests and the log go under a name the host app does not use.
    logger.fault("event=bundle-id-missing")
}

#if DEBUG
    // Debug only: log the settings at launch and on every change (SettingsReloadLog).
    let settingsReloadLog = SettingsReloadLog.start()
#else
    let settingsReloadLog: SettingsChangeObserver? = nil
#endif

// D16, D37: the host app asks this process to quit after replacing the bundle or moving
// it to the Trash (Architecture.md, "Thoát theo yêu cầu của app chủ").
let executablePath = Bundle.main.executablePath ?? ""
let launchedFrom = InputMethodLifecycle.BundleFile.at(executablePath)
if launchedFrom == nil {
    // `shouldQuit` then accepts every quit request, from any process.
    logger.error(
        "event=launch-file-unread exec_path=\(executablePath.isEmpty ? 0 : 1, privacy: .public)")
}
let quitObserver = InputMethodLifecycle.observeQuitRequests(
    inputMethodBundleID: Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod", on: .main
) {
    MainActor.assumeIsolated {
        // Anyone can post this notification: quit only when the bundle on disk changed.
        guard
            InputMethodLifecycle.shouldQuit(
                launchedFrom: launchedFrom,
                now: InputMethodLifecycle.BundleFile.at(executablePath))
        else {
            logger.notice("event=quit-ignored reason=bundle-unchanged")
            return
        }
        logger.notice("event=quit-requested")
        MenuBarPanel.shared.leave()
        NotificationCenter.default.post(name: .lynkKeyQuitRequested, object: nil)
        // Next turn of the run loop, so the controllers' commits reach the clients first.
        DispatchQueue.main.async {
            #if DEBUG
                PerfLog.drainIfStarted(.quit)
            #endif
            exit(0)
        }
    }
}
if quitObserver == nil {
    logger.error("event=quit-observe-failed (the host app falls back to terminating the process)")
}

// Sent by launchd at logout, and by whoever ends the process in the usual way.
signal(SIGTERM, SIG_IGN)
let terminateSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminateSignal.setEventHandler {
    MainActor.assumeIsolated { MenuBarPanel.shared.leave() }
    exit(0)
}
terminateSignal.resume()

// NSApplication keeps the delegate weakly.
let appDelegate = InputMethodAppDelegate()
NSApplication.shared.delegate = appDelegate

withExtendedLifetime((server, settingsReloadLog, quitObserver, terminateSignal, appDelegate)) {
    NSApplication.shared.run()
}
