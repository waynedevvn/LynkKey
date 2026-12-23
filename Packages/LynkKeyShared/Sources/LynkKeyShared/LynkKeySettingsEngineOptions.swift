import LynkKeyEngine

extension LynkKeySettings {
    /// Engine options for these settings; `addMarksToTypedWords` and the app rules are the
    /// input method's.
    public var engineOptions: EngineOptions {
        EngineOptions(
            inputMethod: typingMethod.engineValue,
            tonePlacement: tonePlacement == .modern ? .modern : .classic,
            freeMarking: freeMarking,
            autoRestore: autoRestore,
            advanced: advanced.engineValue
        )
    }
}

extension LynkKeySettings.TypingMethod {
    public var engineValue: EngineOptions.InputMethod {
        switch self {
        case .telex: .telex
        case .vni: .vni
        case .simpleTelex: .simpleTelex
        }
    }
}

extension LynkKeySettings.Advanced {
    public var engineValue: EngineOptions.Advanced {
        switch self {
        case .off: .off
        case .consonantShortcuts: .consonantShortcuts
        case .allowZFWJ: .allowZFWJ
        }
    }
}
