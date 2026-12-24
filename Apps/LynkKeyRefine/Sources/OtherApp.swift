import AppKit
import ApplicationServices
import LynkKeyRefine

/// Reads the window in front, which takes the permission `Permission.selection`. Each call asks
/// the other app and waits for it: never on the main thread.
enum OtherApp {
    /// Chromium and Electron build what they tell only once asked, within seconds.
    private static let wakeTime: TimeInterval = 3
    private static let mostElements = 6000
    private static let mostTime: TimeInterval = 3
    /// How far out a field is looked for around what the user pressed.
    private static let mostParents = 8

    /// The conversation above the field in use; nil when the window shows none.
    ///
    /// - Parameter name: the user's, in chats.
    static func conversation(in pid: pid_t, user name: String) -> Conversation? {
        let app = element(pid)
        let end = Date() + wakeTime
        var isAwake = false
        while !Task.isCancelled {
            if let window = child(app, kAXFocusedWindowAttribute)
                ?? child(app, kAXMainWindowAttribute)
            {
                let (pieces, fields) = texts(in: window)
                let focused = child(app, kAXFocusedUIElementAttribute).flatMap { focused in
                    isField(role(focused)) ? frame(focused) : nil
                }
                if let field = focused ?? fields.max(by: { $0.minY < $1.minY }) {
                    let talk = Conversation(pieces, above: field, user: name)
                    if talk.lines.count > 1 { return talk }
                }
            }
            guard Date() < end else { return nil }
            if !isAwake { wake(app) }
            isAwake = true
            Thread.sleep(forTimeInterval: 0.4)
        }
        return nil
    }

    enum ReadOnlySelection {
        /// Counted from the top of the screen.
        case at(CGRect)
        /// The app does not tell whether there is one, as Telegram and Discord of their messages.
        case untold
        case none
    }

    /// Where the selected text is that the user can only read: the input method has a button of its
    /// own beside text in a field.
    ///
    /// - Parameters:
    ///   - start: where the mouse went down, counted from the top of the screen.
    ///   - isTerminal: all it shows is one field to it, of which only the last line is written in.
    static func readOnlySelection(
        in pid: pid_t, from start: CGPoint, isTerminal: Bool = false
    ) -> ReadOnlySelection {
        let app = element(pid)
        guard let focused = child(app, kAXFocusedUIElementAttribute) else {
            wake(app)
            return isReadOnly(at: start, app) ? .untold : .none
        }
        if isWritten(focused) {
            // The field in use may stay in use while text elsewhere is selected.
            let isInField = (value(focused, kAXSelectedTextAttribute) as? String)?.isEmpty == false
            // A program that takes the mouse, as Claude Code, selects text by itself.
            if isTerminal, !isInField { return isScreen(at: start, app) ? .untold : .none }
            return !isInField && isReadOnly(at: start, app, field: focused) ? .untold : .none
        }
        let marked = value(focused, markers)
        let range = value(focused, kAXSelectedTextRangeAttribute)
        guard marked != nil || range != nil else {
            return isReadOnly(at: start, app) ? .untold : .none
        }
        let place =
            marked.flatMap { rect(focused, "AXBoundsForTextMarkerRange", $0) }
            ?? range.flatMap { rect(focused, kAXBoundsForRangeParameterizedAttribute, $0) }
        return place.flatMap { $0.width > 2 && $0.height > 4 ? .at($0) : nil } ?? .none
    }

    /// Whether the app tells of something at `point` that is no field nor in one; an app that tells
    /// only of its window may have a field there.
    private static func isReadOnly(
        at point: CGPoint, _ app: AXUIElement, field: AXUIElement? = nil
    ) -> Bool {
        if let field, let place = frame(field), place.contains(point) { return false }
        var found: AXUIElement?
        AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &found)
        guard var element = found,
            ![kAXWindowRole, kAXApplicationRole].contains(role(element))
        else { return false }
        for _ in 0..<mostParents {
            if isField(role(element)) { return false }
            guard let parent = child(element, kAXParentAttribute) else { break }
            element = parent
        }
        return true
    }

    /// Whether what a terminal shows is at `point`, not one of its tabs or buttons.
    private static func isScreen(at point: CGPoint, _ app: AXUIElement) -> Bool {
        var found: AXUIElement?
        AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &found)
        return found.map { [kAXScrollAreaRole, kAXTextAreaRole].contains(role($0)) } ?? false
    }

    /// Settable alone is not enough: Discord says so of everything it shows, but only what is
    /// written in has a caret to tell of.
    private static func isWritten(_ element: AXUIElement) -> Bool {
        if isField(role(element)) { return true }
        var isSettable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &isSettable)
        return isSettable.boolValue && value(element, kAXSelectedTextRangeAttribute) != nil
    }

    static func selectedText(in pid: pid_t) -> String? {
        guard let focused = child(element(pid), kAXFocusedUIElementAttribute) else { return nil }
        if let text = value(focused, kAXSelectedTextAttribute) as? String, !text.isEmpty {
            return text
        }
        return value(focused, markers).flatMap {
            answer(focused, "AXStringForTextMarkerRange", $0) as? String
        }
    }

    /// Of the page in the window in use of a browser; one question, answered at once.
    static func pageAddress(in pid: pid_t) -> String? {
        let app = element(pid)
        return (child(app, kAXFocusedWindowAttribute) ?? child(app, kAXMainWindowAttribute))
            .flatMap { value($0, kAXDocumentAttribute) as? String }
    }

    /// Has an app that tells nothing yet begin to, so that it is ready for the first selection.
    static func prepare(_ pid: pid_t) {
        let app = element(pid)
        if child(app, kAXFocusedUIElementAttribute) == nil { wake(app) }
    }

    // MARK: - Elements

    private static let markers = "AXSelectedTextMarkerRange"

    private static func texts(in window: AXUIElement) -> ([Conversation.Piece], [CGRect]) {
        var (pieces, fields): ([Conversation.Piece], [CGRect]) = ([], [])
        var waiting = [window]
        var count = 0
        let end = Date() + mostTime
        while let next = waiting.popLast(), count < mostElements, Date() < end {
            count += 1
            let role = role(next)
            if isField(role) {
                frame(next).map { fields.append($0) }
                continue
            }
            let children = value(next, kAXChildrenAttribute) as? [AXUIElement] ?? []
            waiting.append(contentsOf: children.reversed())
            guard let frame = frame(next) else { continue }
            let text = value(next, kAXValueAttribute) as? String
            if role == kAXStaticTextRole {
                text.map { pieces.append(.init(frame, $0)) }
            } else if children.isEmpty, role == kAXGroupRole || role == kAXCellRole {
                // A message drawn as one element: its text, and who sent it as the description.
                let label = value(next, kAXDescriptionAttribute) as? String
                if let text, !text.isEmpty {
                    pieces.append(.init(frame, text, sender: label))
                } else if let label {
                    pieces.append(.init(frame, label))
                }
            }
        }
        return (pieces, fields)
    }

    private static func isField(_ role: String) -> Bool {
        [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(role)
    }

    private static func element(_ pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1)
        return app
    }

    /// Electron has a switch of its own; Chrome waits for the one screen readers set.
    private static func wake(_ app: AXUIElement) {
        let isElectron =
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            == .success
        if !isElectron {
            AXUIElementSetAttributeValue(
                app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
    }

    private static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return error == .success ? value : nil
    }

    private static func answer(
        _ element: AXUIElement, _ name: String, _ question: CFTypeRef
    ) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element, name as CFString, question, &value)
        return error == .success ? value : nil
    }

    private static func child(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = value(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private static func role(_ element: AXUIElement) -> String {
        value(element, kAXRoleAttribute) as? String ?? ""
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        var (origin, size) = (CGPoint.zero, CGSize.zero)
        guard let position = axValue(value(element, kAXPositionAttribute)),
            let extent = axValue(value(element, kAXSizeAttribute)),
            AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(extent, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private static func rect(
        _ element: AXUIElement, _ name: String, _ range: CFTypeRef
    ) -> CGRect? {
        var rect = CGRect.zero
        guard let found = axValue(answer(element, name, range)),
            AXValueGetValue(found, .cgRect, &rect)
        else { return nil }
        return rect
    }

    private static func axValue(_ value: CFTypeRef?) -> AXValue? {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXValue.self)
    }
}
