import Foundation

/// Tells that keys or clicks went to a terminal without reaching the input method (D43): Ghostty and
/// Rex pass on no click and no shortcut of a menu. After one, as a click into another pane or ⌘V, the
/// line the input method remembers may be another one, and its next letters would join a word that is
/// not there.
///
/// macOS lets any app read how many keys and clicks there were, and when the last one was, but not
/// which. The count of keys may lag behind while keys come fast, so it is compared only over a pause.
public struct UnseenInput {
    public struct Reading: Equatable, Sendable {
        public var keys: UInt32
        public var clicks: UInt32
        /// When the last key went down, in the time of `NSEvent.timestamp`.
        public var lastKey: TimeInterval

        public init(keys: UInt32, clicks: UInt32, lastKey: TimeInterval) {
            self.keys = keys
            self.clicks = clicks
            self.lastKey = lastKey
        }
    }

    /// How long without a key before the count is right, in seconds.
    public static let settle: TimeInterval = 0.4
    /// The time of an event and the one macOS keeps of it are the same but for rounding.
    private static let rounding: TimeInterval = 0.001

    /// The keys counted once the last key seen had settled; nil since a key came.
    private var settledKeys: UInt32?
    private var clicks: UInt32?
    private var lastSeen: TimeInterval = -.infinity

    public init() {}

    /// No key may have come here for a while.
    ///
    /// - Returns: how long to wait before asking again; nil once it is long enough to count from.
    @discardableResult
    public mutating func rested(_ now: Reading, at time: TimeInterval) -> TimeInterval? {
        let left = lastSeen + Self.settle - time
        guard left <= Self.rounding else { return left }
        if settledKeys == nil { settledKeys = now.keys }
        return nil
    }

    /// A key that went down at `time` has come here. Call it for every one, also for those the input
    /// method keeps to itself.
    ///
    /// - Returns: whether something else came before it that did not.
    public mutating func key(at time: TimeInterval, _ now: Reading) -> Bool {
        defer {
            settledKeys = nil
            clicks = now.clicks
            lastSeen = time
        }
        if let clicks, clicks != now.clicks { return true }
        // With a later key already counted, this one cannot be told from an unseen one.
        guard let settledKeys, now.lastKey <= time + Self.rounding else { return false }
        let isCounted = now.lastKey >= time - Self.rounding
        return Int(now.keys &- settledKeys) > (isCounted ? 1 : 0)
    }
}
