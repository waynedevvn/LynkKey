import AppKit
import SwiftUI

extension View {
    /// The material of a small floating control: Liquid Glass, or the closest one before macOS 26.
    @ViewBuilder
    public func glassBackground(_ shape: some InsettableShape, interactive: Bool = false)
        -> some View
    {
        if #available(macOS 26, *) {
            // Clear glass is lost on a plain page: tinted and edged, as the system's controls are.
            let glass = Glass.regular.tint(Color(nsColor: .windowBackgroundColor).opacity(0.5))
            glassEffect(interactive ? glass.interactive() : glass, in: shape)
                .modifier(PanelEdge(shape: shape, lift: 3))
        } else {
            panelBackground(shape)
        }
    }

    /// The material of the system's popovers and menus, which blurs what is behind the window. A
    /// panel to read in keeps the look of the system over any page; glass would turn gray over a
    /// page of the other appearance.
    public func panelBackground(_ shape: some InsettableShape) -> some View {
        let shade = PanelInk.color(
            light: .init(white: 1, alpha: 0.42), dark: .init(white: 0.1, alpha: 0.72))
        return background(shape.fill(shade)).background(PanelMaterial(shape: shape))
            .modifier(PanelEdge(shape: shape))
    }
}

/// Colours of the system's Writing Tools panel, measured beside it.
public enum PanelInk {
    public static let text = color(
        light: .init(white: 0, alpha: 0.72), dark: .init(white: 1, alpha: 0.9))
    public static let line = color(
        light: .init(white: 0, alpha: 0.13), dark: .init(white: 1, alpha: 0.16))

    static func color(light: NSColor, dark: NSColor) -> Color {
        Color(
            nsColor: NSColor(name: nil) {
                $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            })
    }
}

/// The light rim and the shadow.
private struct PanelEdge<S: InsettableShape>: ViewModifier {
    let shape: S
    /// Radius of the shadow, which reaches about 2.5 times as far: whoever draws the panel leaves
    /// that much room, or the window cuts the shadow into a square.
    var lift: CGFloat = 7
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        content
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: dark
                            ? [.white.opacity(0.42), .white.opacity(0.16), .white.opacity(0.28)]
                            : [.white.opacity(0.95), .white.opacity(0.5), .white.opacity(0.8)],
                        startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.75)
            }
            .background {
                // Under a clear panel a plain shadow would show through: only its outside is kept.
                shape.fill(.black)
                    .shadow(color: .black.opacity(dark ? 0.5 : 0.3), radius: lift, y: lift * 0.4)
                    .overlay(shape.stroke(.black.opacity(dark ? 0.7 : 0.25), lineWidth: 0.75))
                    .mask {
                        Rectangle().padding(-30).overlay(shape.blendMode(.destinationOut))
                            .compositingGroup()
                    }
            }
    }
}

private struct PanelMaterial<S: InsettableShape>: NSViewRepresentable {
    let shape: S

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = Masked()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        (view as? Masked)?.path = { shape.path(in: $0).cgPath }
    }

    /// Cut to the shape: a layer mask does not reach the blur behind the window.
    private final class Masked: NSVisualEffectView {
        var path: ((CGRect) -> CGPath)? { didSet { cut() } }

        override func setFrameSize(_ size: NSSize) {
            super.setFrameSize(size)
            cut()
        }

        private func cut() {
            guard let path, bounds.width > 0, bounds.height > 0 else { return }
            maskImage = NSImage(size: bounds.size, flipped: true) { rect in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                context.addPath(path(rect))
                context.setFillColor(.black)
                context.fillPath()
                return true
            }
        }
    }
}
