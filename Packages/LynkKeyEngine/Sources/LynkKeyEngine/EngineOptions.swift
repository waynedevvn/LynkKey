// User-facing engine options. Defaults follow D15.

public struct EngineOptions: Sendable, Equatable {
    public enum InputMethod: Sendable, Equatable {
        /// Telex (D15 default). A lone `w` becomes "ư" (D23).
        case telex
        /// Telex without the lone-`w` rule and without `[ ]` (D29).
        case simpleTelex
        /// VNI: digits are the transform keys (`VietEngine.vniTransform`).
        case vni
    }

    public enum TonePlacement: Sendable, Equatable {
        /// "hoà, thuý" (D15 default).
        case modern
        /// "hòa, thúy".
        case classic
    }

    /// The "Nâng cao" group: one enum because its two options exclude each other (D22).
    public enum Advanced: Sendable, Equatable {
        case off
        /// Consonant shortcuts (D21, `Word.expandedShortcuts`).
        case consonantShortcuts
        /// Accept z, f, w, j as initial consonants (D22); a leading Telex w stays ư (D23).
        case allowZFWJ
    }

    public var inputMethod: InputMethod
    public var tonePlacement: TonePlacement
    /// "Đặt dấu tự do" (D28).
    public var freeMarking: Bool
    /// "Tự khôi phục từ không phải tiếng Việt" (D4): the restore at a word boundary;
    /// spelling checks run either way (D30).
    public var autoRestore: Bool
    public var advanced: Advanced

    public init(
        inputMethod: InputMethod = .telex,
        tonePlacement: TonePlacement = .modern,
        freeMarking: Bool = true,
        autoRestore: Bool = true,
        advanced: Advanced = .off
    ) {
        self.inputMethod = inputMethod
        self.tonePlacement = tonePlacement
        self.freeMarking = freeMarking
        self.autoRestore = autoRestore
        self.advanced = advanced
    }
}
