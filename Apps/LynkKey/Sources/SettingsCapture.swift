#if DEBUG
    import AppKit
    import LynkKeyShared
    import SwiftUI

    /// Debug only: `LynkKey --capture-settings <dir>` writes every tab of the window,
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
            // Straight from the file: some machines have no answer from the icon service of macOS.
            if let icon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns") {
                NSApplication.shared.applicationIconImage = NSImage(contentsOf: icon)
            }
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
            let none = LynkKeySettings(
                aiRefine: true, checkSpelling: true, checkGrammar: true, suggestNext: true)
            var serif = on
            serif.typeface = "Times New Roman"
            let states: [(String, MainWindow.Tab, LynkKeySettings, Bool)] = [
                ("1-home", .home, none, false), ("2-home-service", .home, on, false),
                ("3-ai", .ai, none, false), ("4-ai-add", .ai, none, true),
                ("5-ai-service", .ai, on, false), ("6-shortcuts", .shortcuts, on, false),
                ("7-advanced", .advanced, on, false),
                ("8-advanced-font", .advanced, serif, false),
            ]
            for (name, tab, settings, adds) in states {
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let defaults = UserDefaults(suiteName: suite) ?? .standard
                    defaults.removePersistentDomain(forName: suite)
                    let model = SettingsModel(
                        store: SettingsStore(defaults: defaults, suiteName: suite))
                    model.settings = settings
                    let page = Group {
                        if adds { ServiceForm(service: nil) } else { MainWindow(tab: tab) }
                    }
                    let host = NSHostingController(
                        rootView: page.modifier(FollowsTypeface()).environment(model)
                            // The window is never key here, and would be drawn faded.
                            .environment(\.controlActiveState, .key)
                            .environment(InputSourceStatus(fixed: true, english: true)))
                    host.sceneBridgingOptions = [.toolbars]
                    let window = InUseWindow(contentViewController: host)
                    window.styleMask = [
                        .titled, .closable, .miniaturizable, .resizable, .fullSizeContentView,
                    ]
                    window.titleVisibility = .hidden
                    window.toolbarStyle = .unified
                    window.isReleasedWhenClosed = false
                    window.appearance = NSAppearance(named: appearance)

                    window.center()
                    window.orderFrontRegardless()
                    let mode = appearance == .aqua ? "light" : "dark"
                    await DebugCapture.captureSettled(
                        window, to: folder.appendingPathComponent("\(name)-\(mode).png"), name)
                    window.orderOut(nil)
                }
            }
            UserDefaults.standard.removePersistentDomain(forName: suite)
        }

        /// Draws its switches and buttons as in the window in use, without taking the focus.
        private final class InUseWindow: NSWindow {
            override var isKeyWindow: Bool { true }
            override var isMainWindow: Bool { true }
            @objc func hasKeyAppearance() -> Bool { true }
            @objc func hasMainAppearance() -> Bool { true }
            @objc func _hasActiveAppearance() -> Bool { true }
            @objc func _hasKeyAppearance() -> Bool { true }
        }

        /// One per run, so two runs do not change each other's settings.
        private static let suite =
            "lynkkey.capture.writing.\(ProcessInfo.processInfo.processIdentifier)"
    }
#endif
