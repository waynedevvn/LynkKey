import LynkKeyEngine

/// The typing options as one number, which the settings app writes to the registry and the text
/// service reads: it runs in sandboxed apps too, which can read no file of the user.
public struct PackedOptions: Equatable, Sendable {
    public var engine: EngineOptions
    /// "Add marks to typed words" (D20).
    public var marksTypedWords: Bool

    public init(engine: EngineOptions = EngineOptions(), marksTypedWords: Bool = true) {
        self.engine = engine
        self.marksTypedWords = marksTypedWords
    }

    /// Set in every written value, so that 0 means that nothing was written.
    private static let written: UInt32 = 1 << 31

    public var rawValue: UInt32 {
        let method: UInt32 =
            switch engine.inputMethod {
            case .telex: 0
            case .vni: 1
            case .simpleTelex: 2
            }
        let advanced: UInt32 =
            switch engine.advanced {
            case .off: 0
            case .consonantShortcuts: 1
            case .allowZFWJ: 2
            }
        return Self.written | method | (engine.tonePlacement == .classic ? 1 << 2 : 0)
            | (engine.freeMarking ? 1 << 3 : 0) | (engine.autoRestore ? 1 << 4 : 0)
            | advanced << 5 | (marksTypedWords ? 1 << 7 : 0)
    }

    /// The defaults (D15) for what is not known.
    public init(rawValue: UInt32) {
        self.init()
        guard rawValue & Self.written != 0 else { return }
        engine.inputMethod =
            switch rawValue & 3 {
            case 1: .vni
            case 2: .simpleTelex
            default: .telex
            }
        engine.tonePlacement = rawValue & 1 << 2 == 0 ? .modern : .classic
        engine.freeMarking = rawValue & 1 << 3 != 0
        engine.autoRestore = rawValue & 1 << 4 != 0
        engine.advanced =
            switch rawValue >> 5 & 3 {
            case 1: .consonantShortcuts
            case 2: .allowZFWJ
            default: .off
            }
        marksTypedWords = rawValue & 1 << 7 != 0
    }
}
