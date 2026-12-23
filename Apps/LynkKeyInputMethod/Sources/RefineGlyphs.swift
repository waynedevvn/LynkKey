import LynkKeyShared
import SwiftUI

extension RefineAction {
    var title: LocalizedStringKey {
        switch self {
        case .correct: "Proofread"
        case .clarify: "Rewrite"
        case .shorten: "Concise"
        case .formal: "Professional"
        case .friendly: "Friendly"
        case .expand: "More Detail"
        case .natural: "More Natural"
        case .summarize: "Summary"
        case .keyPoints: "Key Points"
        case .compose: "Write from This"
        case .otherWords: "Other Words"
        case .readerView: "How It Reads"
        case .translate(.english): "Translate to English"
        case .translate(.vietnamese): "Translate to Vietnamese"
        }
    }

    /// Drawn as the system's Writing Tools draw theirs; two of those are no public symbol.
    @ViewBuilder var glyph: some View {
        switch self {
        case .correct: Image(systemName: "text.magnifyingglass")
        case .clarify: RewriteGlyph()
        case .shorten: ConciseGlyph()
        case .formal: Image(systemName: "briefcase")
        case .friendly: Image(systemName: "face.smiling")
        case .expand: Image(systemName: "text.append")
        case .natural: Image(systemName: "leaf")
        case .summarize: Image(systemName: "text.line.first.and.arrowtriangle.forward")
        case .keyPoints: Image(systemName: "list.bullet")
        case .compose: Image(systemName: "square.and.pencil")
        case .otherWords: Image(systemName: "arrow.left.arrow.right")
        case .readerView: Image(systemName: "eye")
        case .translate: Image(systemName: "character.bubble")
        }
    }
}

/// A pencil inside a turning arrow.
struct RewriteGlyph: View {
    var body: some View {
        ZStack {
            Image(systemName: TurningArrow.clockwise)
            Image(systemName: "pencil").font(.system(size: 7.5, weight: .bold)).offset(y: 0.8)
        }
    }
}

/// Lines of text inside an arrow turning back: the original.
struct OriginalGlyph: View {
    var body: some View {
        ZStack {
            Image(systemName: TurningArrow.counterclockwise)
            Image(systemName: "text.alignleft").font(.system(size: 5.5, weight: .bold))
                .offset(y: 0.8)
        }
    }
}

private enum TurningArrow {
    static var clockwise: String { name("clockwise") }
    static var counterclockwise: String { name("counterclockwise") }
    private static func name(_ way: String) -> String {
        if #available(macOS 15, *) { return "arrow.trianglehead.\(way)" }
        return "arrow.\(way)"
    }
}

/// Two lines pressed together from above and below. Drawn as an image: glass dims plain shapes.
private struct ConciseGlyph: View {
    private static let image: NSImage = {
        let image = NSImage(size: CGSize(width: 16, height: 16), flipped: false) { _ in
            NSColor.black.setFill()
            for y in [6.0, 9.1] {
                NSBezierPath(
                    roundedRect: CGRect(x: 0.3, y: y, width: 15.4, height: 1.5), xRadius: 0.75,
                    yRadius: 0.75
                ).fill()
            }
            for (base, tip) in [(15.0, 12.0), (1.6, 4.6)] {
                let arrow = NSBezierPath()
                arrow.move(to: CGPoint(x: 5.9, y: base))
                arrow.line(to: CGPoint(x: 10.1, y: base))
                arrow.line(to: CGPoint(x: 8, y: tip))
                arrow.close()
                arrow.fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }()

    var body: some View { Image(nsImage: Self.image).renderingMode(.template) }
}

/// Lights up under the pointer. The numbers are those of the system's Writing Tools.
struct LitButtonStyle: ButtonStyle {
    let corner: CGFloat
    var resting = 0.0
    @State private var isOver = false
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        // Glass washes a tint of `.primary` out.
        let ink = scheme == .dark ? Color.white : .black
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        configuration.label
            .background(
                shape.fill(
                    ink.opacity(
                        configuration.isPressed ? resting + 0.1 : isOver ? resting + 0.05 : resting)
                )
            )
            .contentShape(shape)
            .onHover { isOver = $0 }
    }
}

/// One line of a panel: an icon and what it does.
struct PanelRow<Glyph: View>: View {
    let title: Text
    let glyph: Glyph
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                glyph
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 18)
                    .padding(.trailing, 8.5)
                title.font(.system(size: 13, weight: .medium))
                Spacer(minLength: 12)
            }
            .padding(.leading, 12)
            .frame(height: 24.5)
        }
        .buttonStyle(LitButtonStyle(corner: 6))
    }
}
