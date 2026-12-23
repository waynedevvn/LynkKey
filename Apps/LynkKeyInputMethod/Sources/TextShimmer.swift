import AppKit

/// The colours that run through the text the AI works on, as in the system's Writing Tools. The
/// app's own text is not touched: the same letters are drawn in colour exactly over it, in a
/// window that lets every click through. An app that does not tell its font gets a soft light
/// over the text instead.
@MainActor
enum TextShimmer {
    /// A word as the app draws it.
    struct Word {
        /// In the text that is worked on.
        var range: NSRange
        var line: NSAttributedString?
        var font = NSFont.systemFont(ofSize: 0)
        var rect = CGRect.zero

        /// The font is the one on the screen: the word is as wide as the app says.
        var fits: Bool {
            guard let line else { return false }
            return abs(line.size().width - rect.width) < max(1.5, rect.width * 0.03)
        }
    }

    /// Each word costs about half a millisecond of calls to the app, on the thread that handles
    /// keys. A longer text gets the soft light.
    static let most = 120
    /// How long `reveal` lasts, and when the words may be underlined.
    static let time = 1.15

    private static let panel = Panel()
    private static var number = 0
    private static var monitor: Any?

    /// Upwards again and again, until the answer comes. No white or pale colour: whether the page
    /// is light or dark is not known.
    static func wait(_ words: [Word], lines: [CGRect]) {
        guard start(words, lines) else { return }
        guard !words.isEmpty else {
            glow(up: true, repeats: true, [.systemPurple, .white, .systemPurple])
            return
        }
        let ink = letters(words)
        dim(ink, until: nil)
        let band = colour(
            ink, [.systemPurple, .systemIndigo, .systemBlue, .systemIndigo, .systemPurple],
            share: 0.9)
        run(band, up: true, time: 1.3, repeats: true)
        panel.orderFrontRegardless()
    }

    /// Once downwards over the new text: through the words in `changes` while the others are dim,
    /// or through all of it.
    static func reveal(_ words: [Word], lines: [CGRect], changes: [NSRange]) {
        guard start(words, lines) else { return }
        end(after: time + 0.1)
        guard !words.isEmpty else {
            glow(
                up: false, repeats: false,
                [.systemBlue, .systemPurple, .systemPink, .systemOrange, .systemYellow])
            return
        }
        let changed = words.filter { word in
            changes.isEmpty || changes.contains { NSIntersectionRange($0, word.range).length > 0 }
        }
        let others = words.filter { word in !changed.contains { $0.range == word.range } }
        if !others.isEmpty { dim(letters(others), until: time) }
        let band = colour(
            letters(changed),
            [.systemYellow, .systemOrange, .systemPink, .systemPurple, .systemBlue], share: 1.5)
        run(band, up: false, time: time, repeats: false)
        panel.orderFrontRegardless()
    }

    /// At once: letters left over a new text would be read together with it.
    static func stop() {
        number += 1
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        panel.clear()
        CATransaction.commit()
        CATransaction.flush()
        panel.orderOut(nil)
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private static let layout = NSLayoutManager()

    /// False when there is nothing to draw on, or the user wants less motion.
    private static func start(_ words: [Word], _ lines: [CGRect]) -> Bool {
        stop()
        let rects = words.isEmpty ? lines : words.map(\.rect)
        guard let first = rects.first, !PanelMotion.reduces else { return false }
        let frame = rects.reduce(first) { $0.union($1) }.insetBy(dx: -12, dy: -4)
        // Whole points, so that the letters fall on the same pixels as the app's.
        panel.setFrame(frame.integral, display: false)
        // Scrolled, or the window dragged: the app's letters are elsewhere.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel, .leftMouseDragged]) {
            _ in MainActor.assumeIsolated { stop() }
        }
        return true
    }

    private static func end(after wait: TimeInterval) {
        let mine = number
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            MainActor.assumeIsolated { if mine == number { stop() } }
        }
    }

    // MARK: - Letters

    /// The words as one picture, to cut colours with.
    private static func letters(_ words: [Word]) -> CGImage? {
        let (frame, scale) = (panel.frame, panel.screen?.backingScaleFactor ?? 2)
        guard
            let context = CGContext(
                data: nil, width: Int(frame.width * scale), height: Int(frame.height * scale),
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.scaleBy(x: scale, y: scale)
        context.setShouldSmoothFonts(false)
        for word in words {
            guard let line = word.line else { continue }
            let font = word.font
            // AppKit's own place for the letters in a line of that font.
            let spare = word.rect.height - layout.defaultLineHeight(for: font)
            let base = word.rect.maxY - spare / 2 - layout.defaultBaselineOffset(for: font)
            context.textPosition = CGPoint(
                x: word.rect.minX - frame.minX,
                y: ((base - frame.minY) * scale).rounded() / scale)
            CTLineDraw(CTLineCreateWithAttributedString(line), context)
        }
        return context.makeImage()
    }

    private static func cut(_ layer: CALayer, by ink: CGImage?) -> CALayer {
        let holder = CALayer()
        holder.frame = CGRect(origin: .zero, size: panel.frame.size)
        let mask = CALayer()
        mask.frame = holder.bounds
        mask.contents = ink
        holder.mask = mask
        holder.addSublayer(layer)
        panel.root.addSublayer(holder)
        return layer
    }

    /// Gray letters over the app's; back to its own at `end`.
    private static func dim(_ ink: CGImage?, until end: TimeInterval?) {
        let gray = CALayer()
        gray.frame = CGRect(origin: .zero, size: panel.frame.size)
        gray.backgroundColor = NSColor.systemGray.cgColor
        _ = cut(gray, by: ink)
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.fillMode = .both
        fade.isRemovedOnCompletion = false
        if let end {
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.1, 0.72, 1]
            fade.duration = end
        } else {
            fade.values = [0, 0.85]
            fade.duration = 0.35
        }
        gray.add(fade, forKey: "dim")
    }

    /// - Parameters:
    ///   - colors: in the order a letter goes through them.
    ///   - share: how tall the band is, in heights of the text.
    private static func colour(
        _ ink: CGImage?, _ colors: [NSColor], share: CGFloat
    ) -> CAGradientLayer {
        let band = gradient(colors.map { $0 }, height: max(70, panel.frame.height * share))
        _ = cut(band, by: ink)
        return band
    }

    // MARK: - Bands

    private static func gradient(_ colors: [NSColor], height: CGFloat) -> CAGradientLayer {
        let band = CAGradientLayer()
        band.frame = CGRect(x: 0, y: -height, width: panel.frame.width, height: height)
        band.colors =
            [colors[0].withAlphaComponent(0).cgColor] + colors.map(\.cgColor)
            + [colors[colors.count - 1].withAlphaComponent(0).cgColor]
        return band
    }

    private static func run(_ band: CAGradientLayer, up: Bool, time: TimeInterval, repeats: Bool) {
        // The first colour leads: at the top of a band that rises, at the bottom of one that falls.
        band.startPoint = CGPoint(x: 0.5, y: up ? 1 : 0)
        band.endPoint = CGPoint(x: 0.5, y: up ? 0 : 1)
        let half = band.frame.height / 2
        let (low, high) = (-half, panel.frame.height + half)
        let move = CABasicAnimation(keyPath: "position.y")
        move.fromValue = up ? low : high
        move.toValue = up ? high : low
        move.duration = time
        move.repeatCount = repeats ? .infinity : 1
        move.fillMode = .both
        move.isRemovedOnCompletion = false
        band.add(move, forKey: "run")
    }

    /// The soft light for an app that does not tell its font.
    private static func glow(up: Bool, repeats: Bool, _ colors: [NSColor]) {
        let size = panel.frame.size
        let band = gradient(
            colors.map { $0.withAlphaComponent(0.24) }, height: max(46, min(size.height * 0.9, 150))
        )
        let edges = CAGradientLayer()
        edges.frame = CGRect(origin: .zero, size: size)
        edges.colors = [NSColor.clear, .black, .black, .clear].map(\.cgColor)
        edges.startPoint = CGPoint(x: 0, y: 0.5)
        edges.endPoint = CGPoint(x: 1, y: 0.5)
        let fade = min(0.25, 14 / max(size.width, 1))
        edges.locations = [0, NSNumber(value: fade), NSNumber(value: 1 - fade), 1]
        let holder = CALayer()
        holder.frame = edges.frame
        holder.mask = edges
        holder.addSublayer(band)
        panel.root.addSublayer(holder)
        run(band, up: up, time: repeats ? 1.15 : 0.7, repeats: repeats)
        panel.orderFrontRegardless()
    }

    private final class Panel: NSPanel {
        let root = CALayer()

        init() {
            super.init(
                contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered, defer: false)
            level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue - 1)
            backgroundColor = .clear
            isOpaque = false
            hasShadow = false
            ignoresMouseEvents = true
            canHide = false
            hidesOnDeactivate = false
            // No fade of its own when it goes.
            animationBehavior = .none
            isReleasedWhenClosed = false
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let view = NSView()
            view.wantsLayer = true
            contentView = view
            view.layer?.addSublayer(root)
        }

        func clear() { for layer in root.sublayers ?? [] { layer.removeFromSuperlayer() } }
    }
}
