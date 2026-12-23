#if DEBUG
    import AppKit
    import LynkKeyShared
    import SwiftUI

    /// Debug only: `LynkKey --capture-settings <dir>` writes every page of the Settings window,
    /// light and dark, as PNG files and exits. The windows never take the focus and the user's
    /// settings are neither read nor saved.
    @MainActor
    enum SettingsCapture {
        static let flag = "--capture-settings"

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
            let deepseek = AIService(
                id: "a", name: "DeepSeek", address: "https://api.deepseek.com",
                model: "deepseek-flash")
            let claude = AIService(
                id: "b", name: "Claude", address: "https://api.anthropic.com/v1",
                model: "claude-haiku-5-5")
            var on = LynkKeySettings(
                aiRefine: true, aiServices: [deepseek, claude], aiServiceID: "a",
                checkSpelling: true, checkGrammar: true, suggestNext: true,
                aiApps: ["com.apple.Notes", "com.apple.mail"])
            on.voice = "Ngắn gọn, thân thiện, xưng mình và gọi bạn. Không dùng dấu chấm than."
            on.ownWords = ["Lynk Key", "deploy", "Zalo"]
            let off = LynkKeySettings()
            let states: [(String, SettingsSection, LynkKeySettings, ThisMacAI)] = [
                ("1-general", .updates, on, .ready), ("2-typing", .typing, on, .ready),
                ("3-smart", .smart, on, .ready), ("4-apps", .apps, on, .ready),
                ("5-writing", .writing, on, .ready), ("5-writing-off", .writing, off, .ready),
                ("6-services", .services, on, .ready), ("6-services-none", .services, off, .ready),
                ("6-services-apple-off", .services, off, .off),
                ("7-personal", .personal, on, .ready), ("7-personal-empty", .personal, off, .ready),
            ]
            for (name, section, settings, thisMac) in states {
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let window = window(section, settings, thisMac, appearance)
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
            _ section: SettingsSection, _ settings: LynkKeySettings, _ thisMac: ThisMacAI,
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
            state.thisMac = thisMac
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
