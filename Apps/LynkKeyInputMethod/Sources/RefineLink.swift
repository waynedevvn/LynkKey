import AppKit
import LynkKeyInputMethodCore
import LynkKeyShared

/// The process's side of the refine helper: one port, and the controller that waits for an
/// answer (`RefineFlow`, `WritingWatch`).
@MainActor
enum RefineLink {
    private static let appGroup = SettingsStore.appGroupIdentifier()
    private static var port: RefinePort?
    private weak static var waiting: LynkKeyInputController?

    /// How long a message waits for the helper to start.
    private static let startWait: TimeInterval = 5

    /// Sends `message` to the helper, which is started only when it is not running; `controller`
    /// gets the answers.
    static func open(_ message: RefineMessage, for controller: LynkKeyInputController) {
        listen(for: controller)
        ask(message)
    }

    /// The same for a message that brings no answer back.
    static func ask(_ message: RefineMessage) {
        guard let appGroup else { return }
        if case .readScreen = message {
            // What stands over the text would be read as part of it.
            WordMarks.clear()
            WritingWatch.stop()
        }
        let name = RefinePort.helperName(appGroup: appGroup)
        RefinePort.send(message, to: name) {
            RefinePort.send(message, to: name, waiting: startWait) {
                settingsLogger.error("event=refine-helper-unreachable")
            }
            startHelper()
        }
    }

    /// `controller` gets the helper's messages from now on.
    private static func listen(for controller: LynkKeyInputController) {
        listen()
        waiting = controller
    }

    /// From the start, as the helper tells of the page in front without being asked.
    static func listen() {
        guard let appGroup, port == nil else { return }
        port = RefinePort(name: RefinePort.inputMethodName(appGroup: appGroup)) { message in
            if case .page(let app, let hidesText) = message {
                FrontPage.note(hidesText, in: app)
            } else {
                waiting?.refineMessage(message)
            }
        }
        if port == nil { settingsLogger.error("event=refine-port-refused") }
    }

    /// Has the helper start the AI tool, which takes most of the wait; it gets no text.
    static func prepare(for controller: LynkKeyInputController) { open(.prepare, for: controller) }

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
