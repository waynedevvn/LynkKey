/// A key with modifiers that the user chose for something Lynk Key does (D47).
public struct KeyShortcut: Codable, Equatable, Hashable, Sendable {
    /// The key's place on the keyboard; on Windows its virtual-key code.
    public var keyCode: UInt16
    /// What is printed on it, for the user.
    public var key: String
    /// The four of `flags`, as `KeyModifiers` has them.
    private var modifiers: UInt

    private static let counted: KeyModifiers = [.control, .option, .shift, .command]

    public var flags: KeyModifiers { .init(rawValue: modifiers) }

    public init(keyCode: UInt16, key: String, flags: KeyModifiers) {
        self.keyCode = keyCode
        self.key = key
        modifiers = flags.intersection(Self.counted).rawValue
    }

    /// Caps Lock and the like do not matter.
    public func matches(keyCode: UInt16, flags: KeyModifiers) -> Bool {
        keyCode == self.keyCode && flags.intersection(Self.counted) == self.flags
    }

    /// In Apple's order.
    public var caps: [String] {
        let named: [(KeyModifiers, String)] = [
            (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
        ]
        return named.filter { flags.contains($0.0) }.map(\.1) + [key]
    }

    /// The same keys, whatever is printed on them.
    public func isSame(as other: KeyShortcut) -> Bool {
        keyCode == other.keyCode && flags == other.flags
    }
}

/// The shortcuts of Lynk Key; nil for one the user turned off.
public struct Shortcuts: Codable, Equatable, Sendable {
    public enum Job: String, CaseIterable, Codable, Sendable {
        /// Opens the menu of a text (D46).
        case help
        /// Translates what is selected in any app.
        case translate
        /// Translates an area of the screen.
        case area
    }

    private var help: KeyShortcut?
    private var translate: KeyShortcut?
    private var area: KeyShortcut?

    public static let standard: Shortcuts = {
        func key(_ code: UInt16, _ name: String) -> KeyShortcut {
            KeyShortcut(keyCode: code, key: name, flags: [.control, .shift])
        }
        #if os(Windows)
            return Shortcuts(help: key(0x52, "R"), translate: key(0x44, "D"), area: key(0x53, "S"))
        #else
            return Shortcuts(help: key(0x0F, "R"), translate: key(0x02, "D"), area: key(0x01, "S"))
        #endif
    }()

    private init(help: KeyShortcut?, translate: KeyShortcut?, area: KeyShortcut?) {
        (self.help, self.translate, self.area) = (help, translate, area)
    }

    public subscript(job: Job) -> KeyShortcut? {
        get {
            switch job {
            case .help: help
            case .translate: translate
            case .area: area
            }
        }
        set {
            switch job {
            case .help: help = newValue
            case .translate: translate = newValue
            case .area: area = newValue
            }
        }
    }

    public enum Refusal: Equatable, Sendable {
        /// It would type, or belongs to the app in use.
        case needsControl
        case taken(Job)
    }

    /// Why `shortcut` cannot be the one of `job`; nil when it can.
    public func refusal(of shortcut: KeyShortcut, for job: Job) -> Refusal? {
        let flags = shortcut.flags
        // The menu's comes through the text field, which is not given keys with ⌘.
        let isFit =
            job == .help
            ? flags.contains(.control) && !flags.contains(.command)
            : flags.contains(.control) || flags.isSuperset(of: [.command, .shift])
                || flags.isSuperset(of: [.command, .option])
        guard isFit else { return .needsControl }
        return Job.allCases.first { $0 != job && self[$0]?.isSame(as: shortcut) == true }
            .map(Refusal.taken)
    }

    private enum CodingKeys: String, CodingKey { case help, translate, area }

    /// One that is missing or unreadable is the standard one; null is off.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func value(_ key: CodingKeys, _ standard: KeyShortcut?) -> KeyShortcut? {
            guard values.contains(key) else { return standard }
            if (try? values.decodeNil(forKey: key)) == true { return nil }
            return (try? values.decode(KeyShortcut.self, forKey: key)) ?? standard
        }
        let standard = Self.standard
        self.init(
            help: value(.help, standard.help), translate: value(.translate, standard.translate),
            area: value(.area, standard.area))
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(help, forKey: .help)
        try values.encode(translate, forKey: .translate)
        try values.encode(area, forKey: .area)
    }
}
