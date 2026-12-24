import AppKit
import LynkKeyInputMethodCore
import LynkKeyShared

/// Underlines wrong words in the app being typed in, and shows the right one when a word is
/// clicked (D46). The line is a window of Lynk Key's above the app, which lets every click through; the
/// app says where its words are.
@MainActor
enum WordMarks {
    private weak static var controller: LynkKeyInputController?
    private static var list = MistakeList()
    /// The corrections stand in the text already, and a click takes one back.
    private static var applied = false
    private static var places: [(id: UUID, rects: [CGRect])] = []
    /// Where the caret was when the marks were made: typing goes on after them.
    private static var caret: Int?
    private static var generation = 0
    private static var monitor: Any?
    private static let popover = AnchoredPopover()
    private static let overlay = Overlay()

    /// - Returns: those the app does not tell the places of.
    @discardableResult
    static func set(
        _ mistakes: [Mistake], in paragraph: NSRange, caret: Int?, applied: Bool,
        for new: LynkKeyInputController
    ) -> [Mistake] {
        if controller !== new || applied != self.applied { list.removeAll() }
        (controller, self.caret, self.applied) = (new, caret, applied)
        list.set(mistakes, in: paragraph)
        refresh()
        return unplaced.map(\.mistake)
    }

    private static var unplaced: [MistakeList.Mark] {
        list.marks.filter { mark in !places.contains { $0.id == mark.id } }
    }

    /// `old` lost its field. Some apps leave and enter it again within a click, which may be a
    /// click on a marked word.
    static func leave(_ old: LynkKeyInputController) {
        guard controller === old, !list.marks.isEmpty else { return }
        generation += 1
        let number = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            MainActor.assumeIsolated {
                if number == generation, !old.isInUse { clear() }
            }
        }
    }

    static func clear() {
        generation += 1
        list.removeAll()
        hide()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// - Parameters:
    ///   - types: the key types a letter where the caret is; any other may move text.
    ///   - isReturn: the key may have sent the message and emptied the field.
    static func key(types: Bool, isReturn: Bool) {
        guard !list.marks.isEmpty else { return }
        generation += 1
        popover.close(atOnce: true)
        guard types, let caret else {
            self.caret = nil
            hide()
            refresh(after: 0.25, isReturn: isReturn)
            return
        }
        list.edit(at: caret)
        places.removeAll { place in !list.marks.contains { $0.id == place.id } }
        draw()
    }

    /// Asks the app again which words are still there, and where.
    static func refresh(afterReturn isReturn: Bool = false) {
        generation += 1
        let number = generation
        guard !list.marks.isEmpty, let controller else {
            clear()
            return
        }
        if isReturn, let caret = controller.caretLocation() { list.returned(caretAt: caret) }
        guard let (checked, new) = controller.measure(list), number == generation else { return }
        (list, places) = (checked, new)
        draw()
        follow()
        checkLater(isReturn: isReturn)
    }

    /// How often the app is asked whether the words are still there, in seconds: a message can be
    /// sent, or a field emptied, in ways no key or click tells.
    private static let checkTime: TimeInterval = 1.2

    /// - Parameter isReturn: apps go on giving the text of a message they have just sent.
    private static func checkLater(isReturn: Bool) {
        guard !places.isEmpty else { return }
        let number = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + (isReturn ? 0.5 : checkTime)) {
            MainActor.assumeIsolated {
                guard number == generation else { return }
                if isReturn, let caret = controller?.caretLocation() {
                    list.returned(caretAt: caret)
                }
                if isReturn || controller?.stands(list) == false { return refresh() }
                checkLater(isReturn: false)
            }
        }
    }

    private static func draw() {
        let lines = places.flatMap { place in
            let spelling = list.marks.first { $0.id == place.id }?.mistake.isSpelling ?? false
            let kind: Line.Kind = applied ? .changed : spelling ? .spelling : .grammar
            return place.rects.map { Line(rect: $0, kind: kind) }
        }
        // The light over a new text passes first.
        overlay.show(lines, after: applied && !PanelMotion.reduces ? TextShimmer.time * 0.85 : 0)
    }

    private static func refresh(after wait: TimeInterval, isReturn: Bool = false) {
        let number = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            MainActor.assumeIsolated { if number == generation { refresh(afterReturn: isReturn) } }
        }
    }

    private static func hide() {
        places = []
        overlay.orderOut(nil)
        popover.close()
    }

    // MARK: - Clicks

    private static func follow() {
        guard monitor == nil, !list.marks.isEmpty else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [
            .leftMouseDown, .leftMouseUp, .leftMouseDragged, .scrollWheel,
        ]) { event in
            let (type, clicks) = (event.type, event.clickCount)
            MainActor.assumeIsolated { mouse(type, clicks: clicks) }
        }
    }

    /// Where the button went down.
    private static var pressed = CGPoint.zero
    /// A hand shakes this far during a click, in points.
    private static let slack: CGFloat = 4

    private static func mouse(_ type: NSEvent.EventType, clicks: Int) {
        switch type {
        case .leftMouseUp:
            // The caret may be anywhere now.
            caret = nil
            let point = NSEvent.mouseLocation
            if clicks == 1,
                let hit = places.first(where: {
                    $0.rects.contains { $0.insetBy(dx: -2, dy: -3).contains(point) }
                })
            {
                show(hit.id)
            } else if places.isEmpty {
                refresh(after: 0.1)
            }
        case .leftMouseDown:
            pressed = NSEvent.mouseLocation
            popover.close()
        default:
            let pointer = NSEvent.mouseLocation
            if type == .leftMouseDragged,
                hypot(pointer.x - pressed.x, pointer.y - pressed.y) <= slack
            {
                return
            }
            // Scrolled, or the window dragged: the words are elsewhere.
            guard !list.marks.isEmpty else { return }
            controller?.placesMoved()
            generation += 1
            if !places.isEmpty { hide() }
            refresh(after: 0.2)
        }
    }

    /// For words the app does not tell the places of.
    static func showFirst(at place: CGRect) {
        guard let mark = unplaced.first else { return }
        show(mark, at: place)
    }

    private static func show(_ id: UUID) {
        guard let mark = list.marks.first(where: { $0.id == id }),
            let rect = places.first(where: { $0.id == id })?.rects.first
        else { return }
        show(mark, at: rect)
    }

    private static func show(_ mark: MistakeList.Mark, at rect: CGRect) {
        let view = WordView(
            mistake: mark.mistake, applied: applied, others: list.marks.count - 1
        ) { act($0, on: mark) }
        popover.show(view, at: rect.insetBy(dx: 0, dy: -2))
    }

    private static func act(_ act: WordView.Act, on mark: MistakeList.Mark) {
        popover.close()
        guard let controller else { return }
        switch act {
        case .ignore, .learn:
            list.remove(mark.id)
            RefineLink.send(.ignore(mark.mistake))
            if act == .learn { controller.learn(mark.mistake.before) }
        case .fix:
            controller.edit { client in
                guard list.fix(mark.id, in: client), applied else { return }
                RefineFlow.tookBack(
                    mark.mistake.after.utf16.count - mark.mistake.length, client: client)
            }
        case .fixAll:
            controller.edit { list.fixAll(in: $0) }
        }
        caret = nil
        refresh(after: 0.05)
    }

    // MARK: - Lines

    private struct Line {
        enum Kind { case spelling, grammar, changed }
        var rect: CGRect
        let kind: Kind
    }

    private final class Overlay: NSPanel {
        private let lines = Lines()

        init() {
            super.init(
                contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered, defer: false)
            // Above any window the user types in, below the panels of Lynk Key.
            level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue - 1)
            backgroundColor = .clear
            isOpaque = false
            hasShadow = false
            ignoresMouseEvents = true
            canHide = false
            hidesOnDeactivate = false
            isReleasedWhenClosed = false
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            contentView = lines
        }

        func show(_ new: [Line], after wait: TimeInterval) {
            guard let first = new.first?.rect else {
                orderOut(nil)
                return
            }
            let all = new.reduce(first) { $0.union($1.rect) }.insetBy(dx: -2, dy: -4)
            setFrame(all, display: false)
            lines.lines = new.map {
                Line(rect: $0.rect.offsetBy(dx: -all.minX, dy: -all.minY), kind: $0.kind)
            }
            lines.needsDisplay = true
            guard !isVisible else { return }
            alphaValue = 0
            orderFrontRegardless()
            let fade = CAKeyframeAnimation(keyPath: "alphaValue")
            fade.duration = wait + 0.25
            fade.values = [0, 0, 1]
            fade.keyTimes = [0, NSNumber(value: wait / fade.duration), 1]
            animations = ["alphaValue": fade]
            animator().alphaValue = 1
        }
    }

    /// Waves as in Word, red for spelling and blue for grammar; a plain line under a word that was
    /// corrected.
    private final class Lines: NSView {
        var lines: [Line] = []

        override func draw(_: CGRect) {
            for line in lines {
                switch line.kind {
                case .spelling: wave(under: line.rect, .systemRed)
                case .grammar: wave(under: line.rect, .systemBlue)
                case .changed:
                    NSColor.systemPurple.setFill()
                    let bar = CGRect(
                        x: line.rect.minX, y: line.rect.minY - 0.5, width: line.rect.width,
                        height: 2)
                    NSBezierPath(roundedRect: bar, xRadius: 1, yRadius: 1).fill()
                }
            }
        }

        private func wave(under rect: CGRect, _ color: NSColor) {
            let (half, height, middle) = (2.1, 1.25, rect.minY + 0.4)
            let path = NSBezierPath()
            path.lineWidth = 1.2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: CGPoint(x: rect.minX, y: middle))
            var x = rect.minX
            var up = true
            while x < rect.maxX - 0.5 {
                let next = min(x + half, rect.maxX)
                let bend = middle + (up ? height : -height) * 1.3
                path.curve(
                    to: CGPoint(x: next, y: middle),
                    controlPoint1: CGPoint(x: x + (next - x) * 0.35, y: bend),
                    controlPoint2: CGPoint(x: x + (next - x) * 0.65, y: bend))
                x = next
                up.toggle()
            }
            color.setStroke()
            path.stroke()
        }
    }
}
