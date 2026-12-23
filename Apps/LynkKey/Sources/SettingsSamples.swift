import LynkKeyShared

/// Every "keys → result" shown in Settings, keys from the mockup and results from the
/// engine (`TypingPreview`), so the window shows only what Lynk Key really types (N5).
enum SettingsSamples {
    /// "Preview" on "Typing" with the user's settings; without "Free mark placement" the
    /// tone keys follow the vowel directly (D28).
    static func preview(_ settings: LynkKeySettings) -> TypingExample {
        let keys: String
        switch (settings.typingMethod, settings.freeMarking) {
        case (.vni, true): keys = "hoa2 binh2, tie61ng Vie65t"
        case (.vni, false): keys = "hoa2 bi2nh, tie61ng Vie65t"
        case (_, true): keys = "hoaf binhf, tieengs Vieetj"
        case (_, false): keys = "hoaf bifnh, tieesng Vieejt"
        }
        return TypingExample(keys: keys, options: settings.engineOptions)
    }

    /// What tells the methods apart, on each choice of method: simple Telex leaves a lone w.
    static func picture(_ method: LynkKeySettings.TypingMethod) -> TypingExample {
        let keys =
            switch method {
            case .telex: "aas"
            case .vni: "a61"
            case .simpleTelex: "w"
            }
        return TypingExample(
            keys: keys, options: LynkKeySettings(typingMethod: method).engineOptions)
    }

    /// The "Smart Typing" examples use the user's typing method with automatic restore
    /// on, since they describe what that switch does.
    static func smart(
        _ keys: String, after displayed: String = "",
        _ method: LynkKeySettings.TypingMethod
    ) -> TypingExample {
        let settings = LynkKeySettings(typingMethod: method, autoRestore: true)
        return TypingExample(keys: keys, after: displayed, options: settings.engineOptions)
    }

    /// Foreign words come back as typed, Vietnamese words keep their marks (D4).
    static func restore(_ method: LynkKeySettings.TypingMethod) -> [TypingExample] {
        let vietnamese = method == .vni ? "vie65t" : "vieetj"
        return ["windows", "Sunrise", vietnamese].map { smart($0, method) }
    }

    /// Both English-looking and a valid syllable: Vietnamese wins (D4, D36).
    static func vietnameseWins(_ method: LynkKeySettings.TypingMethod) -> TypingExample {
        smart(method == .vni ? "lan2" : "car", method)
    }

    /// Doubling the mark key keeps the original letters (D4, D26).
    static func keepOriginal(_ method: LynkKeySettings.TypingMethod) -> TypingExample {
        smart(method == .vni ? "lan22" : "carr", method)
    }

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

    /// "Add marks to typed words" (D20): "hoc" is already in the app, then the nặng key.
    static func addMarks(_ method: LynkKeySettings.TypingMethod) -> TypingExample {
        smart(method == .vni ? "5" : "j", after: "hoc", method)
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
