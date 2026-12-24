import AppKit
import ApplicationServices

/// What macOS lets the helper do only once the user has turned it on in System Settings. The typing
/// part of Lynk Key needs neither (N4).
enum Permission: Sendable {
    /// To read an area of the screen the user picks.
    case screen
    /// To see selected text and conversations in other apps.
    case selection

    /// Read afresh: a running process keeps the first answer about the screen.
    func isGranted() async -> Bool {
        switch self {
        case .selection: AXIsProcessTrusted()
        case .screen:
            await Task.detached { Self.asksNewProcess() }.value
        }
    }

    /// Has macOS put Lynk Key in its list, switched off.
    @MainActor
    func request() {
        switch self {
        case .screen: CGRequestScreenCaptureAccess()
        case .selection:
            // `kAXTrustedCheckOptionPrompt`, a global variable, is not safe to read in Swift 6.
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
    }

    /// Forgets what the user has said about Lynk Key. macOS ties a permission to the signature of the
    /// app: that of another build stays in the list, switched on, and does not count for this one.
    func forget() async {
        guard let id = Bundle.main.bundleIdentifier else { return }
        let service = self == .screen ? "ScreenCapture" : "Accessibility"
        await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            process.arguments = ["reset", service, id]
            guard (try? process.run()) != nil else { return }
            process.waitUntilExit()
        }.value
    }

    var settings: URL {
        let page = self == .screen ? "Privacy_ScreenCapture" : "Privacy_Accessibility"
        return URL(
            string: "x-apple.systempreferences:com.apple.preference.security?\(page)")!
    }

    private static let argument = "--has-screen-access"

    /// Run by the helper itself, whose permission a process it starts shares.
    static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
        guard arguments.dropFirst().first == argument else { return }
        exit(CGPreflightScreenCaptureAccess() ? 0 : 1)
    }

    private static func asksNewProcess() -> Bool {
        guard let helper = Bundle.main.executableURL else { return false }
        let process = Process()
        process.executableURL = helper
        process.arguments = [argument]
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}
