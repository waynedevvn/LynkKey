import LynkKeyShared

/// Every "keys → result" shown in Settings, keys from the mockup and results from the
/// engine (`TypingPreview`), so the window shows only what Lynk Key really types (N5).
enum SettingsSamples {
    /// The hint under the onboarding's try-it field (step 3), for the chosen method.
    static func tryIt(_ method: LynkKeySettings.TypingMethod) -> TypingExample {
        let keys = method == .vni ? "to6i ye6u tie61ng Vie65t" : "tooi yeeu tieengs Vieetj"
        return TypingExample(
            keys: keys, options: LynkKeySettings(typingMethod: method).engineOptions)
    }

    /// The tone-fix hint under the onboarding's try-it field (step 3).
    static func toneFix(_ method: LynkKeySettings.TypingMethod) -> ToneFix {
        let settings = LynkKeySettings(typingMethod: method)
        return method == .vni
            ? ToneFix(typed: "toan1", removeKey: "0", changeKey: "2", settings: settings)
            : ToneFix(typed: "toans", removeKey: "z", changeKey: "f", settings: settings)
    }
}

/// A word typed with the wrong tone, and the keys that remove or change that tone.
struct ToneFix {
    let typed: String
    let removeKey: String
    let changeKey: String
    let removed: TypingExample
    let changed: TypingExample

    init(typed: String, removeKey: String, changeKey: String, settings: LynkKeySettings) {
        self.typed = typed
        self.removeKey = removeKey
        self.changeKey = changeKey
        removed = TypingExample(keys: typed + removeKey, options: settings.engineOptions)
        changed = TypingExample(keys: typed + changeKey, options: settings.engineOptions)
    }
}
