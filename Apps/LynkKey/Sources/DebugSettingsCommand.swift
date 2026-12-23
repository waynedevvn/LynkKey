#if DEBUG
    import Foundation
    import LynkKeyShared

    /// Debug only: `LynkKey --set-typing-method <telex|vni|simpleTelex>` saves the typing method
    /// through the Settings window's store, prints one line and exits without a window, for
    /// `scripts/selftest/app-group.sh`. Run the binary directly, not through `open`, so the
    /// line reaches the terminal.
    enum DebugSettingsCommand {
        static let flag = "--set-typing-method"

        /// Runs the command if `arguments` contain the flag; never returns in that case.
        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard let index = arguments.firstIndex(of: flag) else { return }
            let valueIndex = arguments.index(after: index)
            guard valueIndex < arguments.endIndex,
                let method = LynkKeySettings.TypingMethod(rawValue: arguments[valueIndex])
            else {
                let allowed = LynkKeySettings.TypingMethod.allCases.map(\.rawValue).joined(
                    separator: "|")
                FileHandle.standardError.write(Data("usage: LynkKey \(flag) <\(allowed)>\n".utf8))
                exit(2)
            }

            // As `SettingsModel.appGroup()` chooses.
            let (store, kind, suite): (SettingsStore, String, String) = {
                if let store = SettingsStore.appGroup(),
                    let suite = SettingsStore.appGroupIdentifier()
                {
                    return (store, "appGroup", suite)
                }
                let suite = Bundle.main.bundleIdentifier ?? "LynkKey"
                return (SettingsStore(defaults: .standard, suiteName: suite), "standard", suite)
            }()

            var settings = store.load()
            let previous = settings.typingMethod.rawValue
            settings.typingMethod = method
            store.save(settings)  // also posts the Darwin notification
            // Hand the write to cfprefsd before exiting; false means cfprefsd refused it, and
            // the value read back comes only from this process's cache.
            let synchronized = store.defaults.synchronize()

            let readBack = store.load().typingMethod.rawValue
            print(
                "saved store=\(kind) typingMethod=\(readBack) previous=\(previous) "
                    + "synchronize=\(synchronized ? "ok" : "failed") "
                    + "notification=\(store.changeNotificationName) path=\(plistPath(kind: kind, suite: suite))"
            )
            exit(readBack == method.rawValue ? 0 : 1)
        }

        /// Where the suite's plist lives and whether it exists; "unknown" when the App Group
        /// container cannot be resolved.
        private static func plistPath(kind: String, suite: String) -> String {
            let fileManager = FileManager.default
            let url: URL?
            if kind == "appGroup" {
                url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: suite)?
                    .appendingPathComponent("Library/Preferences/\(suite).plist")
            } else {
                // The app is not sandboxed (D37).
                url = URL(fileURLWithPath: NSHomeDirectory())
                    .appendingPathComponent("Library/Preferences/\(suite).plist")
            }
            guard let url else { return "unknown" }
            let exists = fileManager.fileExists(atPath: url.path)
            return "\(url.path) exists=\(exists ? "yes" : "no")"
        }
    }
#endif
