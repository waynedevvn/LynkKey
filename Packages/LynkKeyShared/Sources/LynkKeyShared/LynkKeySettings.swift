/// Every user-facing setting of Lynk Key, written by the host app and read by the input method
/// (`SettingsStore`).
///
/// Decoding is lenient: a missing key or an unknown value falls back to the D15 default and
/// a malformed app rule is dropped, so settings of another version never make the input
/// method fail (D18).
public struct LynkKeySettings: Sendable, Codable, Equatable {
    /// "Typing method".
    public enum TypingMethod: String, Sendable, Codable, CaseIterable {
        case telex
        case vni
        /// "Simple Telex" (D29).
        case simpleTelex
    }

    /// "Tone mark placement".
    public enum TonePlacement: String, Sendable, Codable, CaseIterable {
        /// "Modern": hoà, thuý.
        case modern
        /// "Classic": hòa, thúy.
        case classic
    }

    /// The "Advanced" group: one value, so the exclusive options of D22 cannot both be on.
    public enum Advanced: String, Sendable, Codable, CaseIterable {
        case off
        /// "Consonant shortcuts" (D21).
        case consonantShortcuts
        /// "Allow consonants z, f, w, j" (D22).
        case allowZFWJ
    }

    public var typingMethod: TypingMethod
    public var tonePlacement: TonePlacement
    /// "Free mark placement" (D28).
    public var freeMarking: Bool
    /// "Restore non-Vietnamese words" (D4, D30, D33).
    public var autoRestore: Bool
    /// "Add marks to typed words" (D20), handled by the input method rather than
    /// `EngineOptions`.
    public var addMarksToTypedWords: Bool
    public var advanced: Advanced
    /// The refine panel opens with its shortcut (D46).
    public var aiRefine: Bool
    /// The AI services the user added, in display order.
    public private(set) var aiServices: [AIService]
    /// The one in use; nil is the AI of this Mac, which sends nothing.
    public var aiServiceID: String?
    /// Mistakes are pointed out while writing (D46): spelling by the dictionary, grammar by AI (`reader`).
    public var checkSpelling: Bool
    public var checkGrammar: Bool
    /// The next words are suggested while writing (D46).
    public var suggestNext: Bool
    /// Better ways to say a message are suggested while writing in a chat (D48).
    public var suggestVersions: Bool
    /// Bundle IDs of the apps whose text the AI service may read without being asked.
    public var aiApps: [String]
    /// Those where the user said no when asked in the app itself (D48).
    public private(set) var refusedApps: [String]
    /// How the user writes, in their words or as a sample: the AI writes that way (D46).
    public var voice: String
    /// The user's name in chats, which tells their messages from the others' (D48).
    public var chatName: String
    /// The button of selected text also stands beside text that is only read, in any app. On until the
    /// user refuses the permission it needs (D48).
    public var offersAnywhere: Bool
    /// Names and terms that are right as the user writes them.
    public var ownWords: [String]
    public var shortcuts: Shortcuts
    /// The typeface of Lynk Key's own windows, by its name on this computer; empty for the usual one
    /// (D25).
    public var typeface: String
    /// Lynk Key's icon in place of the system's input menu (D2).
    public var ownMenuBarIcon: Bool
    /// Per-app rules (D5, D13), at most one per bundle ID, in display order.
    public private(set) var appRules: [AppRule]

    public init(
        typingMethod: TypingMethod = .telex,
        tonePlacement: TonePlacement = .modern,
        freeMarking: Bool = true,
        autoRestore: Bool = true,
        addMarksToTypedWords: Bool = true,
        advanced: Advanced = .off,
        aiRefine: Bool = true,
        aiServices: [AIService] = [],
        aiServiceID: String? = nil,
        checkSpelling: Bool = true,
        checkGrammar: Bool = true,
        suggestNext: Bool = true,
        suggestVersions: Bool = true,
        aiApps: [String] = [],
        refusedApps: [String] = [],
        voice: String = "",
        chatName: String = "",
        offersAnywhere: Bool = true,
        ownWords: [String] = [],
        shortcuts: Shortcuts = .standard,
        typeface: String = "",
        ownMenuBarIcon: Bool = true,
        appRules: [AppRule] = []
    ) {
        self.typingMethod = typingMethod
        self.tonePlacement = tonePlacement
        self.freeMarking = freeMarking
        self.autoRestore = autoRestore
        self.addMarksToTypedWords = addMarksToTypedWords
        self.advanced = advanced
        self.aiRefine = aiRefine
        self.aiServices = aiServices
        self.aiServiceID = aiServiceID
        self.checkSpelling = checkSpelling
        self.checkGrammar = checkGrammar
        self.suggestNext = suggestNext
        self.suggestVersions = suggestVersions
        self.aiApps = aiApps
        self.refusedApps = refusedApps
        self.voice = voice
        self.chatName = chatName
        self.offersAnywhere = offersAnywhere
        self.ownWords = ownWords
        self.shortcuts = shortcuts
        self.typeface = typeface
        self.ownMenuBarIcon = ownMenuBarIcon
        self.appRules = Self.merged(appRules)
    }

    /// D15.
    public static let defaults = LynkKeySettings()

    /// What to do by itself while the user writes (D46); nil for nothing.
    public var writingHelp: WritingHelp? {
        let help = WritingHelp(
            spelling: checkSpelling, grammar: checkGrammar, next: suggestNext,
            versions: suggestVersions)
        return help.isEmpty ? nil : help
    }

    /// Who reads what is written in `app` without being asked: the service only where the user let
    /// it, else the AI of this Mac (nil), which sends nothing.
    public func reader(in app: String) -> AIService? {
        aiApps.contains(app) ? aiService : nil
    }

    public mutating func letServiceRead(_ isAllowed: Bool, in app: String) {
        aiApps.removeAll { $0 == app }
        refusedApps.removeAll { $0 == app }
        if isAllowed { aiApps.append(app) } else { refusedApps.append(app) }
    }

    /// The AI service in use; nil is the AI of this Mac.
    public var aiService: AIService? {
        aiServices.first { $0.id == aiServiceID }
    }

    /// Adds `service` and uses it, or replaces the one with its ID.
    public mutating func upsert(_ service: AIService) {
        if let index = aiServices.firstIndex(where: { $0.id == service.id }) {
            aiServices[index] = service
        } else {
            aiServices.append(service)
            aiServiceID = service.id
        }
    }

    /// Text goes to another service only once the user chooses it: after the one in use comes the AI
    /// of this Mac.
    public mutating func removeService(_ id: String) {
        aiServices.removeAll { $0.id == id }
        if aiServiceID == id { aiServiceID = nil }
    }

    /// Most characters of `voice`, and most own words: both go with a request.
    public static let maxVoice = 1_500
    public static let maxOwnWords = 500

    /// Adds a name or term, once whatever its case.
    public mutating func learn(_ word: String) {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty, ownWords.count < Self.maxOwnWords,
            !ownWords.contains(where: { $0.lowercased() == word.lowercased() })
        else { return }
        ownWords.append(word)
    }

    // MARK: - D22: two switches over one value

    /// Turning it on turns `allowZFWJ` off (D22).
    public var consonantShortcuts: Bool {
        get { advanced == .consonantShortcuts }
        set {
            if newValue {
                advanced = .consonantShortcuts
            } else if advanced == .consonantShortcuts {
                advanced = .off
            }
        }
    }

    /// Turning it on turns `consonantShortcuts` off (D22).
    public var allowZFWJ: Bool {
        get { advanced == .allowZFWJ }
        set {
            if newValue {
                advanced = .allowZFWJ
            } else if advanced == .allowZFWJ {
                advanced = .off
            }
        }
    }

    // MARK: - App rules (D5, D13)

    public func rule(for bundleID: String) -> AppRule? {
        appRules.first { $0.bundleID == bundleID }
    }

    /// At most one rule per bundle ID: a later rule replaces the earlier one in its place.
    static func merged(_ rules: [AppRule]) -> [AppRule] {
        var result: [AppRule] = []
        result.reserveCapacity(rules.count)
        var index: [String: Int] = [:]
        index.reserveCapacity(rules.count)
        for rule in rules {
            if let i = index[rule.bundleID] {
                result[i] = rule
            } else {
                index[rule.bundleID] = result.count
                result.append(rule)
            }
        }
        return result
    }

    /// Adds `rule`, or replaces the existing rule for the same bundle ID in place.
    public mutating func upsert(_ rule: AppRule) {
        if let index = appRules.firstIndex(where: { $0.bundleID == rule.bundleID }) {
            appRules[index] = rule
        } else {
            appRules.append(rule)
        }
    }

    public mutating func removeRule(for bundleID: String) {
        appRules.removeAll { $0.bundleID == bundleID }
    }

    // MARK: - Codable (lenient)

    private enum CodingKeys: String, CodingKey {
        case typingMethod, tonePlacement, freeMarking, autoRestore, addMarksToTypedWords
        case advanced, aiRefine, aiServices, aiServiceID, checkSpelling, checkGrammar, suggestNext,
            suggestVersions, aiApps, refusedApps
        case appRules, voice, chatName, offersAnywhere, ownWords, shortcuts,
            typeface, ownMenuBarIcon
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = LynkKeySettings.defaults
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            // `try?` also absorbs unknown enum raw values and wrong types.
            ((try? c.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
        }
        let rules = Self.decodeRules(c)
        self.init(
            typingMethod: value(.typingMethod, d.typingMethod),
            tonePlacement: value(.tonePlacement, d.tonePlacement),
            freeMarking: value(.freeMarking, d.freeMarking),
            autoRestore: value(.autoRestore, d.autoRestore),
            addMarksToTypedWords: value(.addMarksToTypedWords, d.addMarksToTypedWords),
            advanced: value(.advanced, d.advanced),
            aiRefine: value(.aiRefine, d.aiRefine),
            aiServices: value(.aiServices, [Lenient<AIService>]()).compactMap(\.value),
            aiServiceID: value(.aiServiceID, d.aiServiceID),
            checkSpelling: value(.checkSpelling, d.checkSpelling),
            checkGrammar: value(.checkGrammar, d.checkGrammar),
            suggestNext: value(.suggestNext, d.suggestNext),
            suggestVersions: value(.suggestVersions, d.suggestVersions),
            aiApps: Array(value(.aiApps, d.aiApps).prefix(Self.maxAppRules)),
            refusedApps: Array(value(.refusedApps, d.refusedApps).prefix(Self.maxAppRules)),
            voice: String(value(.voice, d.voice).prefix(Self.maxVoice)),
            chatName: String(value(.chatName, d.chatName).prefix(Self.maxChatName)),
            offersAnywhere: value(.offersAnywhere, d.offersAnywhere),
            ownWords: Array(value(.ownWords, d.ownWords).prefix(Self.maxOwnWords)),
            shortcuts: value(.shortcuts, d.shortcuts),
            typeface: String(value(.typeface, d.typeface).prefix(Self.maxTypeface)),
            ownMenuBarIcon: value(.ownMenuBarIcon, d.ownMenuBarIcon),
            appRules: rules
        )
    }

    /// Most app rules read from stored settings: far more than a Mac has apps, and few enough
    /// to decode fast at every change notification, which any process can post (D18). The
    /// next save drops the rest.
    public static let maxAppRules = 4096
    static let maxChatName = 60
    static let maxTypeface = 100

    /// The `appRules` array up to `maxAppRules`, dropping malformed elements.
    private static func decodeRules(_ c: KeyedDecodingContainer<CodingKeys>) -> [AppRule] {
        guard var array = try? c.nestedUnkeyedContainer(forKey: .appRules) else { return [] }
        var rules: [AppRule] = []
        var read = 0
        while !array.isAtEnd, read < maxAppRules {
            read += 1
            guard let element = try? array.decode(Lenient<AppRule>.self) else { break }
            if let rule = element.value { rules.append(rule) }
        }
        return rules
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(typingMethod, forKey: .typingMethod)
        try c.encode(tonePlacement, forKey: .tonePlacement)
        try c.encode(freeMarking, forKey: .freeMarking)
        try c.encode(autoRestore, forKey: .autoRestore)
        try c.encode(addMarksToTypedWords, forKey: .addMarksToTypedWords)
        try c.encode(advanced, forKey: .advanced)
        try c.encode(aiRefine, forKey: .aiRefine)
        try c.encode(aiServices, forKey: .aiServices)
        try c.encodeIfPresent(aiServiceID, forKey: .aiServiceID)
        try c.encode(checkSpelling, forKey: .checkSpelling)
        try c.encode(checkGrammar, forKey: .checkGrammar)
        try c.encode(suggestNext, forKey: .suggestNext)
        try c.encode(suggestVersions, forKey: .suggestVersions)
        try c.encode(aiApps, forKey: .aiApps)
        try c.encode(refusedApps, forKey: .refusedApps)
        try c.encode(voice, forKey: .voice)
        try c.encode(chatName, forKey: .chatName)
        try c.encode(offersAnywhere, forKey: .offersAnywhere)
        try c.encode(ownWords, forKey: .ownWords)
        try c.encode(shortcuts, forKey: .shortcuts)
        try c.encode(typeface, forKey: .typeface)
        try c.encode(ownMenuBarIcon, forKey: .ownMenuBarIcon)
        try c.encode(appRules, forKey: .appRules)
    }
}

/// Decodes `T` or yields `nil` instead of failing the whole array.
struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: any Decoder) throws {
        value = try? T(from: decoder)
    }
}
