#if DEBUG
    import AppKit
    import DauRefine
    import DauShared
    import SwiftUI

    /// Debug only: `Dau --capture-refine-settings <dir>` writes the "Writing with AI" section in
    /// each state, light and dark, as PNG files and exits. No window is shown, no tool is
    /// looked for and no setting is read or saved.
    @MainActor
    enum RefineSettingsCapture {
        static let flag = "--capture-refine-settings"

        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
                return
            }
            let folder = URL(fileURLWithPath: arguments[index + 1])
            _ = NSApplication.shared
            Task {
                await capture(to: folder)
                exit(0)
            }
            RunLoop.main.run()
        }

        private static func capture(to folder: URL) async {
            let found: [AITool] = [.claude, .antigravity, .codex]
            let states: [(String, DauSettings, [AITool])] = [
                ("1-off", DauSettings(), found),
                ("2-on", DauSettings(aiRefine: true, aiTool: "claude"), found),
                ("3-tool-gone", DauSettings(aiRefine: true, aiTool: "codex"), [.claude]),
                ("4-no-tool", DauSettings(), []),
            ]
            for (name, settings, tools) in states {
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let view = Form {
                        RefineSettingsSection(settings: .constant(settings), tools: tools)
                    }
                    .formStyle(.grouped)
                    .frame(width: 500)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.controlActiveState, .key)
                    let host = NSHostingView(rootView: view)
                    let window = NSWindow(
                        contentRect: CGRect(origin: .zero, size: host.fittingSize),
                        styleMask: .borderless, backing: .buffered, defer: false)
                    window.appearance = NSAppearance(named: appearance)
                    window.contentView = host
                    host.layoutSubtreeIfNeeded()
                    try? await Task.sleep(for: .milliseconds(200))
                    guard let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                        continue
                    }
                    host.cacheDisplay(in: host.bounds, to: image)
                    let mode = appearance == .aqua ? "light" : "dark"
                    try? image.representation(using: .png, properties: [:])?
                        .write(to: folder.appendingPathComponent("\(name)-\(mode).png"))
                }
            }
        }
    }
#endif
