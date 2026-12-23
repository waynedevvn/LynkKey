import Carbon.HIToolbox
import Foundation

/// The system's input menu in the menu bar. Lynk Key's own icon shows the same letter and more, so
/// one of the two is enough: the system's is hidden while the input method runs, and given back
/// when it goes, so the menu bar is never without both.
public struct SystemInputMenu {
    public static let domain = "com.apple.TextInputMenu"
    public static let key = "visible"
    /// Set while it is Lynk Key that hid it, not the user.
    private static let hidItKey = "HidSystemInputMenu"

    var defaults: UserDefaults
    var read: () -> Bool = {
        CFPreferencesAppSynchronize(domain as CFString)
        return CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? Bool ?? true
    }
    var write: (Bool) -> Void = {
        CFPreferencesSetAppValue(key as CFString, $0 as CFBoolean, domain as CFString)
        CFPreferencesAppSynchronize(domain as CFString)
    }

    /// - Parameter defaults: where it is kept that Lynk Key hid the menu: shared by the input
    ///   method and the app.
    public init(defaults: UserDefaults) { self.defaults = defaults }

    public var isVisible: Bool { read() }
    public var isHiddenByLynkKey: Bool { defaults.bool(forKey: Self.hidItKey) }

    public func hide() {
        guard read() else { return }
        // First: whoever sees the menu change knows who did it.
        defaults.set(true, forKey: Self.hidItKey)
        write(false)
    }

    /// Shows it again if Lynk Key hid it.
    public func giveBack() {
        guard isHiddenByLynkKey else { return }
        forget()
        write(true)
    }

    /// The user has shown it: it is no longer Lynk Key's to give back.
    public func forget() { defaults.removeObject(forKey: Self.hidItKey) }

    /// Whether the input source in use is an input method of someone else, whose own commands are in
    /// the system's menu. A keyboard layout, such as ABC, has none.
    public static func isNeeded(besides bundleID: String) -> Bool {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return false
        }
        func text(_ key: CFString) -> String {
            TISGetInputSourceProperty(source, key).map {
                Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
            } ?? ""
        }
        return text(kTISPropertyInputSourceType) != kTISTypeKeyboardLayout as String
            && !text(kTISPropertyInputSourceID).hasPrefix(bundleID)
    }
}
