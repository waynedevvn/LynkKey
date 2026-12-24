import SwiftUI

/// Lynk Key's own icons: one round stroke of even weight in a 24-unit square, with one accent in
/// the system's accent colour. Drawn as paths, so they are sharp at every size and take the
/// colour of the text around them.
public struct LynkGlyph: View {
    public enum Name: Sendable, CaseIterable {
        case mistakes, nextWords, selection, rewrite, friendly, formal, natural, concise, expand
        case summary, keyPoints, compose, reader, translate, otherWords
        case reply, more, area, copied, update
        case key, address, model, thisMac, service, person, words, home, advanced
    }

    private let name: Name
    private let size: CGFloat
    private let isPlain: Bool

    /// - Parameter plain: the accent takes the colour of the rest, on a filled background.
    public init(_ name: Name, size: CGFloat = 18, plain: Bool = false) {
        self.name = name
        self.size = size
        isPlain = plain
    }

    public var body: some View {
        let style = StrokeStyle(lineWidth: size * 0.083, lineCap: .round, lineJoin: .round)
        ZStack {
            Lines(commands: name.lines.main).stroke(style: style)
            if isPlain {
                Lines(commands: name.lines.accent).stroke(style: style)
            } else {
                Lines(commands: name.lines.accent).stroke(.tint, style: style)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// A path in 24 units: "M x y", "L x y", "C x1 y1 x2 y2 x y", "O x y r" (a circle),
    /// "R x y w h r" (a rounded rectangle).
    private struct Lines: Shape {
        let commands: String

        func path(in rect: CGRect) -> Path {
            var path = Path()
            var words = commands.split(separator: " ")[...]
            func number() -> CGFloat {
                words.popFirst().flatMap { Double($0) }.map { CGFloat($0) } ?? 0
            }
            func point() -> CGPoint { CGPoint(x: number(), y: number()) }
            while let command = words.popFirst() {
                switch command {
                case "M": path.move(to: point())
                case "L": path.addLine(to: point())
                case "C":
                    let (a, b, end) = (point(), point(), point())
                    path.addCurve(to: end, control1: a, control2: b)
                case "O":
                    let (center, radius) = (point(), number())
                    path.move(to: CGPoint(x: center.x + radius, y: center.y))
                    path.addArc(
                        center: center, radius: radius, startAngle: .zero, endAngle: .degrees(360),
                        clockwise: false)
                case "R":
                    let (origin, width, height) = (point(), number(), number())
                    let radius = number()
                    path.addRoundedRect(
                        in: CGRect(origin: origin, size: CGSize(width: width, height: height)),
                        cornerSize: CGSize(width: radius, height: radius), style: .continuous)
                default: break
                }
            }
            let scale = min(rect.width, rect.height) / 24
            return path.applying(
                CGAffineTransform(scaleX: scale, y: scale)
                    .concatenating(.init(translationX: rect.minX, y: rect.minY)))
        }
    }
}

extension LynkGlyph.Name {
    fileprivate var lines: (main: String, accent: String) {
        switch self {
        case .mistakes:
            (
                "M 8 19 L 5 21 L 5 17.4 C 3.7 16.6 3 15.3 3 13.8 L 3 8 C 3 5.8 4.8 4 7 4 L 17 4 C 19.2 4 21 5.8 21 8 L 21 13.8 C 21 16.7 19.2 18 17 18 L 9.5 18",
                "M 8.5 11.2 L 11 13.6 L 15.6 8.6"
            )
        case .nextWords:
            (
                "M 7 4 L 7 20 M 4.5 4 L 9.5 4 M 4.5 20 L 9.5 20",
                "M 13 12 L 13.01 12 M 17 12 L 17.01 12 M 21 12 L 21.01 12"
            )
        case .selection:
            (
                "M 4 6 L 11 6 M 4 12 L 13 12 M 4 18 L 17 18",
                "M 18 3 C 18.4 6 19.2 6.8 22 7.2 C 19.2 7.6 18.4 8.4 18 11.4 C 17.6 8.4 16.8 7.6 14 7.2 C 16.8 6.8 17.6 6 18 3"
            )
        case .rewrite:
            (
                "M 20 12 C 20 16.4 16.4 20 12 20 C 8.6 20 5.7 17.9 4.6 15 M 4 12 C 4 7.6 7.6 4 12 4 C 14.9 4 17.4 5.5 18.8 7.8 M 19.4 4 L 19 8 L 15 7.8",
                "M 9.6 14.4 L 10 12.4 L 13.6 8.8 L 15.2 10.4 L 11.6 14 L 9.6 14.4"
            )
        case .friendly:
            (
                "O 12 12 8.6 M 9 9.6 L 9.01 9.6 M 15 9.6 L 15.01 9.6",
                "M 8.4 13.6 C 9.4 16.6 14.6 16.6 15.6 13.6"
            )
        case .formal:
            (
                "R 3.4 7.4 17.2 12 3 M 8.8 7.2 L 8.8 6 C 8.8 4.8 9.6 4 10.8 4 L 13.2 4 C 14.4 4 15.2 4.8 15.2 6 L 15.2 7.2",
                "M 3.8 12.6 C 8 14.6 16 14.6 20.2 12.6"
            )
        case .natural:
            (
                "M 5 19 C 4 10 10 4.4 20 4.4 C 20.4 14 15 19.6 7.4 17.6",
                "M 5 19.6 C 7 15 10 12 14 10"
            )
        case .concise:
            (
                "M 4 10.6 L 20 10.6 M 4 14.4 L 20 14.4",
                "M 9.6 4 L 12 6.6 L 14.4 4 M 9.6 21 L 12 18.4 L 14.4 21"
            )
        case .expand:
            (
                "M 4 5 L 20 5 M 4 9.6 L 20 9.6 M 4 14.2 L 11 14.2",
                "M 17 13.4 L 17 20 M 14.2 17.4 L 17 20.2 L 19.8 17.4"
            )
        case .summary: ("M 4 5 L 20 5 M 4 9 L 20 9 M 4 13 L 14 13", "M 4 19 L 20 19")
        case .keyPoints:
            (
                "M 10 6 L 20 6 M 10 12 L 20 12 M 10 18 L 20 18",
                "M 5 6 L 5.01 6 M 5 12 L 5.01 12 M 5 18 L 5.01 18"
            )
        case .reply:
            (
                "M 11 18 L 9.6 18 L 6 20.6 L 6 17.6 C 4.6 17 4 15.8 4 14.2 L 4 8 C 4 5.8 5.8 4 8 4 L 16 4 C 18.2 4 20 5.8 20 8 L 20 10",
                "M 16.6 13 L 13.6 16 L 16.6 19 M 13.8 16 L 18 16 C 19.8 16 21 17.2 21 19"
            )
        case .more:
            ("O 12 12 8.6", "M 8.2 12 L 8.21 12 M 12 12 L 12.01 12 M 15.8 12 L 15.81 12")
        case .area:
            (
                "M 4 8.4 L 4 7 C 4 5.3 5.3 4 7 4 L 8.4 4 M 15.6 4 L 17 4 C 18.7 4 20 5.3 20 7 L 20 8.4 M 20 15.6 L 20 17 C 20 18.7 18.7 20 17 20 L 15.6 20 M 8.4 20 L 7 20 C 5.3 20 4 18.7 4 17 L 4 15.6",
                "M 8.4 10.2 L 15.6 10.2 M 8.4 14 L 13 14"
            )
        case .copied:
            (
                "R 8.4 8.4 11.6 11.6 3",
                "M 5 15 C 4.3 14.6 4 14 4 13.200 L 4 7 C 4 5.3 5.3 4 7 4 L 13.200 4 C 14 4 14.6 4.3 15 5"
            )
        case .update:
            (
                "M 4 15.4 L 4 17 C 4 18.7 5.3 20 7 20 L 17 20 C 18.7 20 20 18.7 20 17 L 20 15.4",
                "M 12 4 L 12 14.6 M 7.8 10.6 L 12 14.8 L 16.2 10.6"
            )
        case .compose:
            (
                "M 12 5 L 7.4 5 C 5.4 5 4 6.4 4 8.4 L 4 16.6 C 4 18.6 5.4 20 7.4 20 L 15.6 20 C 17.6 20 19 18.6 19 16.6 L 19 12",
                "M 10 14 L 10.6 11 L 18 3.6 L 20.4 6 L 13 13.4 L 10 14"
            )
        case .reader:
            ("M 2.6 12 C 6.6 4.8 17.4 4.8 21.4 12 C 17.4 19.2 6.6 19.2 2.6 12", "O 12 12 2.8")
        case .translate:
            (
                "M 3 6 L 13 6 M 8 4 L 8 6 M 11 6 C 10 10 7 13 3.6 14.4 M 5.4 9 C 6.6 11.6 9 13.6 11.6 14.4",
                "M 12.4 20.4 L 16.6 10.6 L 20.8 20.4 M 14 17 L 19.2 17"
            )
        case .otherWords:
            (
                "M 4 8.4 L 19.4 8.4 M 16 5 L 19.6 8.4 L 16 11.8",
                "M 20 15.8 L 4.6 15.8 M 8 12.4 L 4.4 15.8 L 8 19.2"
            )
        case .key: ("O 8 15.6 4.4 M 11.2 12.4 L 19.6 4", "M 16 7.6 L 19 10.6")
        case .address:
            (
                "M 10 14 C 8 12 8 9.6 9.8 7.8 L 12.6 5 C 14.4 3.2 17 3.2 18.8 5 C 20.6 6.8 20.6 9.4 18.8 11.2 L 17.4 12.6",
                "M 14 10 C 16 12 16 14.4 14.2 16.2 L 11.4 19 C 9.6 20.8 7 20.8 5.2 19 C 3.4 17.2 3.4 14.6 5.2 12.8 L 6.6 11.4"
            )
        case .model:
            (
                "M 12 3 L 20 7.4 L 20 16.6 L 12 21 L 4 16.6 L 4 7.4 L 12 3",
                "M 4.4 7.6 L 12 11.8 L 19.6 7.6 M 12 11.8 L 12 20.6"
            )
        case .thisMac:
            ("R 4 4.6 16 11 2.4 M 2.6 19.4 L 21.4 19.4", "M 9.4 10.2 L 11.4 12 L 14.8 8.4")
        case .service: ("M 13 3 L 5 13.4 L 11.4 13.4", "M 11.4 13.4 L 11 21 L 19 10.6 L 12.6 10.6")
        case .person:
            (
                "O 10 8 4 M 3 20 C 3.6 15.6 6.4 14 10 14 C 12 14 13.8 14.5 15 15.6",
                "M 17 5 L 17 8 M 20.6 5 L 20.6 8"
            )
        case .words:
            (
                "M 12 6.6 C 9.6 5 6.6 4.6 3.6 5 L 3.6 18 C 6.6 17.6 9.6 18 12 19.6 C 14.4 18 17.4 17.6 20.4 18 L 20.4 5 C 17.4 4.6 14.4 5 12 6.6",
                "M 12 6.6 L 12 19.4"
            )
        case .home:
            (
                "R 2.8 6 18.4 12 3 M 8 14.6 L 16 14.6",
                "M 7 10 L 7.01 10 M 12 10 L 12.01 10 M 17 10 L 17.01 10"
            )
        case .advanced:
            (
                "M 4 7.6 L 11 7.6 M 17.4 7.6 L 20 7.6 M 4 16.4 L 6.6 16.4 M 13 16.4 L 20 16.4",
                "O 14.2 7.6 2.8 O 9.8 16.4 2.8"
            )
        }
    }
}
