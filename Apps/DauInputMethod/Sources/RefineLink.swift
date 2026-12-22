import AppKit
import DauInputMethodCore
import DauShared

/// The process's side of the refine helper: one port, and the controller that waits for an
/// answer (`RefineSession`).
@MainActor
enum RefineLink {
    private static let appGroup = SettingsStore.appGroupIdentifier()
    private static var port: RefinePort?
    private weak static var waiting: DauInputController?

    /// How long a message waits for the helper to start.
    private static let startWait: TimeInterval = 5

    /// Sends `message`, starting the helper; `controller` gets the answers.
    static func open(_ message: RefineMessage, for controller: DauInputController) {
        guard let appGroup else { return }
        if port == nil {
            port = RefinePort(name: RefinePort.inputMethodName(appGroup: appGroup)) {
                waiting?.refineMessage($0)
            }
            if port == nil { settingsLogger.error("event=refine-port-refused") }
        }
        waiting = controller
        RefinePort.send(
            message, to: RefinePort.helperName(appGroup: appGroup), waiting: startWait
        ) {
            settingsLogger.error("event=refine-helper-unreachable")
        }
        startHelper()
    }

    static func send(_ message: RefineMessage) {
        guard let appGroup else { return }
        RefinePort.send(message, to: RefinePort.helperName(appGroup: appGroup))
    }

    /// Off the main thread, which handles keys: the signature check reads the whole host app.
    /// Always a new process: one that is quitting would not take the message, and a second one
    /// ends at once when the first still listens.
    private static func startHelper() {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let helper = HostApp.refineHelper() else {
                settingsLogger.error("event=refine-helper-not-found")
                return
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            configuration.addsToRecentItems = false
            configuration.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: helper, configuration: configuration) {
                _, error in
                guard let error else { return }
                settingsLogger.error("event=refine-helper-failed code=\((error as NSError).code)")
            }
        }
    }
}
