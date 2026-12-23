import Foundation

/// The system's input menu in the menu bar. Lynk Key's own icon shows the same letter and more, so
/// one of the two is enough: hidden when the user asks for that, and given back when Lynk Key goes.
struct SystemInputMenu {
    private static let domain = "com.apple.TextInputMenu"
    private static let key = "visible"
    /// Set while it is Lynk Key that hid it, not the user.
    private static let hidItKey = "HidSystemInputMenu"

    var defaults = UserDefaults.standard
    var read: () -> Bool = {
        CFPreferencesAppSynchronize(domain as CFString)
        return CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? Bool ?? true
    }
    var write: (Bool) -> Void = {
        CFPreferencesSetAppValue(key as CFString, $0 as CFBoolean, domain as CFString)
        CFPreferencesAppSynchronize(domain as CFString)
    }

    var isVisible: Bool { read() }

    func hide() {
        guard read() else { return }
        write(false)
        defaults.set(true, forKey: Self.hidItKey)
    }

    func show() {
        write(true)
        defaults.removeObject(forKey: Self.hidItKey)
    }

    /// For the uninstall: without it the user would be left with no input menu at all.
    func giveBack() {
        if defaults.bool(forKey: Self.hidItKey) { show() }
    }
}
