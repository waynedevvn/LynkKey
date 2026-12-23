import AppKit
import LynkKeyInputMethodCore
import SwiftUI

/// Shows `SelectionButtonView` where the mouse ends selecting text in the app being typed in.
///
/// macOS tells an input method nothing about a selection, but gives any app the mouse events of
/// the others without a permission; key events are not asked for. The button takes no focus, so
/// the app keeps its selection.
@MainActor
enum SelectionButton {
    /// The controller whose app is in use, while the refine switch is on.
    private weak static var controller: LynkKeyInputController?
    private static var monitor: Any?
    private static var gesture = SelectionGesture()
    private static var panel: FloatingPanel<SelectionButtonView>?
    /// The selection the button was last shown for, until the next click.
    private static var offered: NSRange?
    enum Spot {
        /// Under the end of the text, as the bars that apps show over a selection stand above it.
        case below(CGPoint)
        /// Over the line at this rectangle.
        case above(CGRect)
    }

    /// Where the button stood, for the menu to open there.
    private(set) static var place = CGRect.zero
    /// What `NSPasteboard.changeCount` was when the text was selected.
    private(set) static var copies = NSPasteboard.general.changeCount
    /// Tells the latest gesture from the checks still waiting for an older one.
    private static var generation = 0

    /// When the app may have applied the selection, in seconds after the mouse went up.
    private static let checks: [TimeInterval] = [0.12, 0.45]
    /// The button leaves by itself after this long.
    private static let life: TimeInterval = 8

    static func start(for new: LynkKeyInputController) {
        controller = new
        log("start \(ObjectIdentifier(new).hashValue % 9973)")
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) {
            event in
            let (type, clicks) = (event.type, event.clickCount)
            MainActor.assumeIsolated { mouse(type, clicks: clicks) }
        }
    }

    /// `old` is no longer in use; nil stops for any controller. The mouse is still followed: some
    /// apps leave and enter their field again within the click that begins a selection.
    static func stop(for old: LynkKeyInputController?) {
        log(
            "stop \(old.map { ObjectIdentifier($0).hashValue % 9973 } ?? 0) mine=\(controller === old)"
        )
        guard old == nil || controller === old else { return }
        controller = nil
        panel?.hide()
    }

    /// Stops following the mouse: the refine switch is off.
    static func turnOff() {
        stop(for: nil)
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// A key may have selected text: ⌘A, or ⇧ with a key that moves the caret. The button shows
    /// only when the app tells where that text is.
    static func keyboardSelected() {
        hide()
        // ⌘C also comes here, after ⌘A.
        if offered == nil { copies = NSPasteboard.general.changeCount }
        check(0, at: nil, generation)
    }

    /// A key was typed in `new`'s field, so that is the one in use, whatever order activations
    /// and deactivations came in.
    static func keyDown(in new: LynkKeyInputController) {
        if controller !== new { start(for: new) }
        hide()
    }

    static func hide() {
        generation += 1
        panel?.hide()
    }

    private static func mouse(_ type: NSEvent.EventType, clicks: Int) {
        let point = NSEvent.mouseLocation
        guard type == .leftMouseUp else {
            hide()
            offered = nil
            gesture.mouseDown(at: point)
            return
        }
        let selects = gesture.mouseUp(at: point, clickCount: clicks)
        log(
            "mouse-up selects=\(selects ? 1 : 0) clicks=\(clicks) field=\(controller == nil ? 0 : 1)"
        )
        guard selects else { return }
        copies = NSPasteboard.general.changeCount
        check(0, at: point, generation)
    }

    /// Debug builds only: which step a missing button stopped at; numbers and words, no text (D8).
    private static func log(_ step: @autoclosure () -> String) {
        #if DEBUG
            let line = step()
            settingsLogger.notice("event=selection-button \(line, privacy: .public)")
        #endif
    }

    private static func check(_ index: Int, at point: CGPoint?, _ number: Int) {
        guard index < checks.count else { return }
        let wait = checks[index] - (index > 0 ? checks[index - 1] : 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            MainActor.assumeIsolated {
                guard number == generation, let controller else {
                    log("check=\(index) dropped field=\(controller == nil ? 0 : 1)")
                    return
                }
                let selected = controller.selectedRange()
                log("check=\(index) selected=\(selected == nil ? 0 : 1)")
                if let selected {
                    // ⌘C on text already offered: the button does not come back.
                    guard point != nil || selected != offered else { return }
                    offered = selected
                    let spot = controller.buttonSpot(of: selected, pointer: point)
                    log("place told=\(spot == nil ? 0 : 1)")
                    // The pointer is by the text only when it has just selected it.
                    let pointed = point.map { Spot.below(CGPoint(x: $0.x, y: $0.y - 12)) }
                    if let spot = spot ?? pointed { show(spot) }
                } else {
                    check(index + 1, at: point, number)
                }
            }
        }
    }

    private static func show(_ spot: Spot) {
        let panel = panel ?? makePanel()
        self.panel = panel
        let (margin, size) = (SelectionButtonView.margin, SelectionButtonView.size)
        switch spot {
        case .below(let point):
            place = CGRect(x: point.x, y: point.y, width: 1, height: 20)
            panel.show(
                at: CGPoint(x: point.x - size / 2 - margin, y: point.y + margin - 4),
                lineHeight: 30)
        case .above(let line):
            place = CGRect(x: line.minX + size / 2, y: line.minY, width: 1, height: line.height)
            panel.show(
                at: CGPoint(x: line.minX - margin, y: line.maxY + 4 + size + margin), lineHeight: 0)
        }
        if let controller { RefineLink.prepare(for: controller) }
        let number = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + life) {
            MainActor.assumeIsolated { if number == generation { hide() } }
        }
    }

    private static func makePanel() -> FloatingPanel<SelectionButtonView> {
        let title = String(
            localized: "Refine or Translate…",
            comment: "VoiceOver, the button beside selected text.")
        return FloatingPanel(
            SelectionButtonView(title: title) {
                let controller = controller
                hide()
                controller?.refineSelection()
            })
    }
}
