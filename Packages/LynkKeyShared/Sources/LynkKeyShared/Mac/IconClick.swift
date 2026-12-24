import Foundation

/// Whether a press of the icon in the menu bar opens the panel. macOS may tell of one press twice, to
/// the icon and as a click in another app, in either order: the panel closes at the second kind, and
/// the same press must not open it again.
public struct IconClick: Sendable {
    private var opened: TimeInterval = -.infinity
    private var closed: TimeInterval = -.infinity

    /// Its two forms may bear different times. Nobody presses twice on purpose as fast as this.
    private static let same: TimeInterval = 0.25

    public init() {}

    /// - Parameter time: of the press, in seconds since the Mac started.
    public mutating func opens(at time: TimeInterval) -> Bool {
        guard abs(time - closed) > Self.same else { return false }
        opened = time
        return true
    }

    /// Whether a click in another app closes the panel: not the late form of the press that opened it.
    public mutating func closes(at time: TimeInterval) -> Bool {
        guard time > opened + Self.same else { return false }
        closed = time
        return true
    }
}
