#if DEBUG
    import AppKit
    import LynkKeyRefine
    import LynkKeyShared
    import SwiftUI

    /// Debug only: `LynkKey --capture-writing-settings <dir>` writes the Settings window on the
    /// "Writing with AI" page in each state, and on the other pages, light and dark, as PNG
    /// files and exits. The windows never take the focus, no tool is looked for and the user's
    /// settings are neither read nor saved.
    @MainActor
    enum WritingSettingsCapture {
        static let flag = "--capture-writing-settings"

        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
                return
            }
            let folder = URL(fileURLWithPath: arguments[index + 1])
            NSApplication.shared.setActivationPolicy(.accessory)
            Task {
                await capture(to: folder)
                exit(0)
            }
            NSApplication.shared.run()
        }

        private static func capture(to folder: URL) async {
            let found: [AITool] = [.deepseek, .claude, .antigravity, .codex]
            let on = LynkKeySettings(aiRefine: true, aiTool: "deepseek", checkSpelling: true)
            var writing = on
            writing.checkGrammar = true
            writing.suggestNext = true
            var apps = writing
            apps.aiApps = ["com.apple.Notes", "com.apple.mail"]
            let states: [(String, SettingsSection, LynkKeySettings, [AITool])] = [
                ("1-off", .writing, LynkKeySettings(), found), ("2-on", .writing, on, found),
                ("3-no-app", .writing, writing, found), ("4-apps", .writing, apps, found),
                (
                    "5-tool-gone", .writing, LynkKeySettings(aiRefine: true, aiTool: "codex"),
                    [.claude]
                ),
                ("6-no-tool", .writing, LynkKeySettings(), []),
                ("7-typing", .typing, on, found), ("8-smart", .smart, on, found),
                ("9-apps", .apps, on, found),
            ]
            for (name, section, settings, tools) in states {
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let window = window(section, settings, tools, appearance)
                    let mode = appearance == .aqua ? "light" : "dark"
                    await DebugCapture.captureSettled(
                        window, to: folder.appendingPathComponent("\(name)-\(mode).png"), name)
                    window.orderOut(nil)
                    window.contentViewController = nil
                }
            }
            UserDefaults.standard.removePersistentDomain(forName: suite)
        }

        /// One per run, so two runs do not change each other's settings.
        private static let suite =
            "lynkkey.capture.writing.\(ProcessInfo.processInfo.processIdentifier)"

        private static func window(
            _ section: SettingsSection, _ settings: LynkKeySettings, _ tools: [AITool],
            _ appearance: NSAppearance.Name
        ) -> NSWindow {
            let defaults = UserDefaults(suiteName: suite) ?? .standard
            defaults.removePersistentDomain(forName: suite)
            let model = SettingsModel(store: SettingsStore(defaults: defaults, suiteName: suite))
            model.settings = settings
            let environment = SettingsEnvironment(
                model: model, inputSource: InputSourceStatus(fixed: true, english: false),
                actions: nil, layoutProbe: nil, openWindow: nil)
            let state = SettingsWindowState(section)
            state.tools = tools
            let window = NSWindow(
                contentRect: CGRect(origin: .zero, size: SettingsScene.defaultSize),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: appearance)
            window.toolbarStyle = .unified
            window.contentViewController = SettingsSplitViewController(
                sidebar: SettingsSidebarRoot(state: state, environment: environment),
                detail: SettingsDetailRoot(state: state, environment: environment))
            window.setContentSize(SettingsScene.defaultSize)
            window.center()
            window.orderFrontRegardless()
            return window
        }
    }
#endif
