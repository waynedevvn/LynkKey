import AppKit
import ServiceManagement
import os

/// Lynk Key at login, when the user asks for it (D2). macOS starts the input method by itself once a
/// source of Lynk Key is selected; this selects one, and may show the window.
@MainActor
@Observable
final class LoginStart {
    private(set) var isOn = LoginStart.agent.status == .enabled
    var showsWindow = UserDefaults.standard.bool(forKey: LoginStart.windowKey) {
        didSet { UserDefaults.standard.set(showsWindow, forKey: Self.windowKey) }
    }

    private static let agent = SMAppService.agent(plistName: "com.waynedevvn.lynkkey.login.plist")
    fileprivate static let windowKey = "ShowsWindowAtLogin"

    func set(_ isOn: Bool) {
        do {
            if isOn { try Self.agent.register() } else { try Self.agent.unregister() }
        } catch {
            Logger.app.error(
                "event=login-start-failed \(LoggedError.words(error), privacy: .public)")
        }
        // Turned off in System Settings, it can be turned on only there.
        if isOn, Self.agent.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        reload()
    }

    /// The user can change it in System Settings.
    func reload() { isOn = Self.agent.status == .enabled }

    /// Before the app goes to the Trash.
    static func remove() { try? agent.unregister() }
}

/// `LynkKey --at-login`: what the launch agent runs, a process without a window.
enum LoginCommand {
    static let flag = "--at-login"

    @MainActor
    static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
        guard arguments.dropFirst().contains(flag) else { return }
        // macOS runs the agent also when it is turned on, from the window that is then open.
        let own = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(
            withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        guard others.allSatisfy({ $0.processIdentifier == own }) else { exit(0) }
        LynkSource.chooseIfOther()
        guard UserDefaults.standard.bool(forKey: LoginStart.windowKey) else { exit(0) }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        let isOpen = DispatchSemaphore(value: 0)
        NSWorkspace.shared.openApplication(
            at: Bundle.main.bundleURL, configuration: configuration
        ) { _, error in
            if let error {
                Logger.app.error(
                    "event=login-window-failed \(LoggedError.words(error), privacy: .public)")
            }
            isOpen.signal()
        }
        _ = isOpen.wait(timeout: .now() + 30)
        exit(0)
    }
}
