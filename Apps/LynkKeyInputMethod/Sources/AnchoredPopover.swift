import AppKit
import LynkKeyShared
import SwiftUI

/// A popover that points at a place on the screen, over the app being typed in. Drawn here to
/// the measures of the system's: a click in an `NSPopover` takes the caret from the app.
@MainActor
final class AnchoredPopover {
    private var panel: FloatingPanel<AnyView>?

    /// - Parameter edge: the side of `rect` to stand on, left (`.minX`) or below (`.minY`); the
    ///   other one is taken when the screen has no room.
    func show(_ content: some View, at rect: CGRect, edge: NSRectEdge) {
        let area =
            (NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main)?.visibleFrame
            ?? .infinite
        let size = NSHostingView(rootView: content).fittingSize
        let place = BubblePlace(size: size, at: rect, edge: edge, in: area)
        let view = AnyView(
            content
                .padding(place.side.edge, BubbleShape.arrow)
                .panelBackground(BubbleShape(side: place.side, offset: place.offset))
                .padding(BubblePlace.margin)
                .environment(\.controlActiveState, .key))
        let panel = panel ?? FloatingPanel(view)
        self.panel = panel
        panel.show(view, in: place.frame, from: place.tip)
    }

    func close(atOnce: Bool = false) { panel?.hide(atOnce: atOnce) }
}

/// The side of the bubble its arrow is on.
enum BubbleSide {
    case right, top, bottom

    var edge: Edge.Set {
        switch self {
        case .right: .trailing
        case .top: .top
        case .bottom: .bottom
        }
    }
}

/// Where a bubble stands so that its arrow points at a rectangle, and it stays on the screen.
struct BubblePlace {
    /// Around the bubble, for its shadow.
    static let margin: CGFloat = 14
    let side: BubbleSide
    /// Of the arrow's tip along its side, from the left or the top.
    let offset: CGFloat
    let frame: CGRect

    /// The tip of the arrow, within `frame`.
    var tip: UnitPoint {
        switch side {
        case .right:
            UnitPoint(x: 1 - Self.margin / frame.width, y: (Self.margin + offset) / frame.height)
        case .top: UnitPoint(x: (Self.margin + offset) / frame.width, y: Self.margin / frame.height)
        case .bottom:
            UnitPoint(x: (Self.margin + offset) / frame.width, y: 1 - Self.margin / frame.height)
        }
    }

    init(size: CGSize, at rect: CGRect, edge: NSRectEdge, in area: CGRect) {
        let arrow = BubbleShape.arrow
        let gap: CGFloat = 2
        // The arrow stays off the round corners.
        func kept(_ tip: CGFloat, _ length: CGFloat) -> CGFloat {
            let least = BubbleShape.corner + BubbleShape.base / 2
            return length > least * 2 ? min(max(tip, least), length - least) : length / 2
        }
        var body = CGRect(origin: .zero, size: size)
        if edge == .minX, rect.minX - gap - arrow - size.width >= area.minX {
            side = .right
            body.origin.x = rect.minX - gap - arrow - size.width
            body.origin.y = min(
                max(rect.midY - size.height / 2, area.minY), area.maxY - size.height)
            offset = kept(body.maxY - rect.midY, size.height)
            body.size.width += arrow
        } else {
            let below = rect.minY - gap - arrow - size.height >= area.minY
            side = below ? .top : .bottom
            body.origin.x = min(max(rect.midX - size.width / 2, area.minX), area.maxX - size.width)
            body.origin.y = below ? rect.minY - gap - arrow - size.height : rect.maxY + gap
            offset = kept(rect.midX - body.minX, size.width)
            body.size.height += arrow
        }
        frame = body.insetBy(dx: -Self.margin, dy: -Self.margin)
    }
}

/// A rounded rectangle with an arrow, as the system's popovers have.
struct BubbleShape: InsettableShape {
    static let arrow: CGFloat = 11
    static let base: CGFloat = 28
    static let corner: CGFloat = 18

    let side: BubbleSide
    let offset: CGFloat
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> BubbleShape {
        var shape = self
        shape.inset += amount
        return shape
    }

    func path(in rect: CGRect) -> Path {
        var body = rect
        switch side {
        case .right: body.size.width -= Self.arrow
        case .top:
            body.origin.y += Self.arrow
            body.size.height -= Self.arrow
        case .bottom: body.size.height -= Self.arrow
        }
        let tip: CGPoint =
            switch side {
            case .right: CGPoint(x: rect.maxX - inset * 1.4, y: rect.minY + offset)
            case .top: CGPoint(x: rect.minX + offset, y: rect.minY + inset * 1.4)
            case .bottom: CGPoint(x: rect.minX + offset, y: rect.maxY - inset * 1.4)
            }
        body = body.insetBy(dx: inset, dy: inset)
        let box = Path(
            roundedRect: body, cornerRadius: Self.corner - inset, style: .continuous)
        return box.union(arrow(to: tip, from: body))
    }

    /// Two curves that leave the side smoothly and meet in a round tip.
    private func arrow(to tip: CGPoint, from body: CGRect) -> Path {
        let half = Self.base / 2
        /// `along` the side from the tip, `out` from the side towards it.
        func point(_ along: CGFloat, _ out: CGFloat) -> CGPoint {
            switch side {
            case .right:
                CGPoint(x: body.maxX + (tip.x - body.maxX) * out, y: tip.y + along)
            case .top:
                CGPoint(x: tip.x + along, y: body.minY + (tip.y - body.minY) * out)
            case .bottom:
                CGPoint(x: tip.x + along, y: body.maxY + (tip.y - body.maxY) * out)
            }
        }
        var path = Path()
        // From inside the box, so that the union leaves no seam.
        path.move(to: point(-half, -0.3))
        path.addLine(to: point(-half, 0))
        path.addCurve(
            to: point(-2.5, 0.88), control1: point(-half * 0.6, 0), control2: point(-5.5, 0.62))
        path.addQuadCurve(to: point(2.5, 0.88), control: point(0, 1.1))
        path.addCurve(
            to: point(half, 0), control1: point(5.5, 0.62), control2: point(half * 0.6, 0))
        path.addLine(to: point(half, -0.3))
        path.closeSubpath()
        return path
    }
}
