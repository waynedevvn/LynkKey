#if DEBUG
    import AppKit

    /// Debug only: a page of text and colour that fills the screen, for pictures of the panels that
    /// stand over other apps (`--capture-panels`, `--capture-reading`). It touches no other app.
    @MainActor
    public final class CapturePage {
        public static let text = "Em đã gữi báo cáo, chị sem giúp em nhé."
        private static let font = NSFont.systemFont(ofSize: 17)

        /// Of the sentence, word by word, as the page draws them.
        public private(set) var words: [(range: NSRange, line: NSAttributedString, rect: CGRect)] =
            []
        public var font: NSFont { Self.font }
        private let window: NSWindow

        /// - Parameter top: from the top of the screen to the sentence, in points.
        public init(isDark: Bool, top: CGFloat = 330) {
            NSApp.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            let screen =
                NSScreen.screens.first?.frame ?? CGRect(x: 0, y: 0, width: 1920, height: 1080)
            window = NSWindow(
                contentRect: screen, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let view = Page(frame: CGRect(origin: .zero, size: screen.size))
            view.isDark = isDark
            var x: CGFloat = 520
            var location = 0
            let ink = NSColor(white: isDark ? 0.92 : 0.1, alpha: 1)
            for word in Self.text.components(separatedBy: " ") {
                let line = NSAttributedString(
                    string: word, attributes: [.font: Self.font, .foregroundColor: ink])
                let size = line.size()
                let rect = CGRect(
                    x: x, y: screen.height - top - size.height, width: size.width,
                    height: size.height)
                words.append((NSRange(location: location, length: word.utf16.count), line, rect))
                x += size.width + 4.8
                location += word.utf16.count + 1
            }
            view.words = words.map { ($0.line, $0.rect) }
            window.contentView = view
            window.orderFrontRegardless()
        }

        /// Of the whole sentence, on the screen.
        public var place: CGRect { words.reduce(words[0].rect) { $0.union($1.rect) } }

        public func close() { window.orderOut(nil) }

        private final class Page: NSView {
            var isDark = false
            var words: [(NSAttributedString, CGRect)] = []

            override func draw(_ dirtyRect: NSRect) {
                NSColor(white: isDark ? 0.13 : 0.97, alpha: 1).setFill()
                bounds.fill()
                let colors: [NSColor] = [.systemBlue, .systemOrange, .systemGreen, .systemPink]
                for (index, color) in colors.enumerated() {
                    color.setFill()
                    let x = 440 + CGFloat(index) * 230
                    NSBezierPath(
                        roundedRect: CGRect(x: x, y: bounds.height - 640, width: 190, height: 200),
                        xRadius: 16, yRadius: 16
                    ).fill()
                }
                for (line, rect) in words { line.draw(at: rect.origin) }
            }
        }
    }
#endif
