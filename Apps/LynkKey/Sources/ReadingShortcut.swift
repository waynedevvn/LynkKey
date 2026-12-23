import AppKit
import CoreServices

/// "Translate with Lynk Key" in the Services menu of every app, and its shortcut (D47). The helper
/// inside the app offers it, and macOS looks for services only in the apps it knows.
enum ReadingShortcut {
    /// ⌃⇧D, as in the helper's Info.plist. The user can change it in System Settings.
    static let keys = ["⌃", "⇧", "D"]

    /// ⌃⇧S, which the input method registers (`ScreenShortcut`).
    static let areaKeys = ["⌃", "⇧", "S"]

    static func register() {
        let helper = Bundle.main.bundleURL.appendingPathComponent(
            "Contents/Library/Helpers/LynkKeyRefine.app")
        // Reads the bundle from disk.
        DispatchQueue.global(qos: .utility).async {
            let status = LSRegisterURL(helper as CFURL, true)
            installLogger.notice("event=register-reading status=\(status)")
            DispatchQueue.main.async { NSUpdateDynamicServices() }
        }
    }
}
