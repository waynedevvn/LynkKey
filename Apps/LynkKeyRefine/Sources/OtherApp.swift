import AppKit
import ApplicationServices
import LynkKeyRefine

/// Reads the window in front, which takes the permission `Permission.selection`. Each call asks
/// the other app and waits for it: never on the main thread.
enum OtherApp {
    /// Chromium and Electron build what they tell only once asked, within seconds.
    private static let wakeTime: TimeInterval = 6
    private static let mostElements = 6000
    private static let mostTime: TimeInterval = 3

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

    /// Where the selected text is that the user can only read: the input method has a button of its
    /// own beside text in a field. Counted from the top of the screen.
    static func readOnlySelection(in pid: pid_t) -> CGRect? {
        let app = element(pid)
        guard let focused = child(app, kAXFocusedUIElementAttribute) else {
            wake(app)
            return nil
        }
        var isSettable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(focused, kAXValueAttribute as CFString, &isSettable)
        guard !isField(role(focused)), !isSettable.boolValue else { return nil }
        let place =
            value(focused, markers).flatMap { rect(focused, "AXBoundsForTextMarkerRange", $0) }
            ?? value(focused, kAXSelectedTextRangeAttribute).flatMap {
                rect(focused, kAXBoundsForRangeParameterizedAttribute, $0)
            }
        return place.flatMap { $0.width > 2 && $0.height > 4 ? $0 : nil }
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
