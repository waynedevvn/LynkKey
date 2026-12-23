import LynkKeyEngine
import LynkKeyShared

/// Applies settings to one controller's engine.
public enum EngineSettings {
    /// Gives `engine` the options of `settings`; true if they changed.
    ///
    /// A change first drops the word being typed, without a restore (D4): its letters were
    /// built under the old rules, and continuing it under the new ones could replace text
    /// the user never typed that way.
    @discardableResult
    public static func apply(_ settings: LynkKeySettings, to engine: inout VietEngine) -> Bool {
        let options = settings.engineOptions
        guard engine.options != options else { return false }
        engine.reset()
        engine.options = options
        return true
    }
}

/// Folds the change notifications of a burst into one reload: any process may post the
/// settings notification as often as it likes (D18), and each reload decodes the settings.
///
/// The reload calls `willReload` before it reads, so a change that comes while it reads
/// schedules the next one.
public struct ChangeCoalescer {
    /// Short enough that a change made in the Settings app applies by the next key typed.
    public static let delay: Double = 0.1

    /// A reload is scheduled and has not run yet.
    private(set) var isScheduled = false

    public init() {}

    /// True when the caller must schedule a reload.
    public mutating func noteChange() -> Bool {
        guard !isScheduled else { return false }
        isScheduled = true
        return true
    }

    /// Call before reading the settings.
    public mutating func willReload() {
        isScheduled = false
    }
}
