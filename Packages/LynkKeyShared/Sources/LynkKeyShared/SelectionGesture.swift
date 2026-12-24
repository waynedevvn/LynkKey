#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Tells a mouse gesture that selects text (a drag, a double click) from a plain click, so the
/// app is asked for its selection only when there may be a new one (N3).
public struct SelectionGesture {
    /// A hand shakes this far during a click, in points.
    static let slack: CGFloat = 4

    private var down: CGPoint?

    public init() {}

    public mutating func mouseDown(at point: CGPoint) { down = point }

    /// Whether the gesture that ends here may have selected text.
    public mutating func mouseUp(at point: CGPoint, clickCount: Int) -> Bool {
        defer { down = nil }
        guard let down else { return false }
        return clickCount >= 2 || abs(point.x - down.x) > Self.slack
            || abs(point.y - down.y) > Self.slack
    }
}
