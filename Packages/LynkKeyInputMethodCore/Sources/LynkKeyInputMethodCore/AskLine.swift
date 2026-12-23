import Foundation
import LynkKeyEngine

/// What the user types into the menu, one line. The menu cannot take the keyboard, or the app would
/// lose the caret, so the keys that reach the input method are typed here instead.
public struct AskLine {
    public private(set) var text = ""
    private var engine: VietEngine?

    /// - Parameter options: nil types every key as it is (`InputMode.passesKeys`).
    public init(options: EngineOptions?) {
        engine = options.map { VietEngine(options: $0) }
    }

    /// Longest request, in characters.
    static let limit = 300

    public mutating func type(_ key: Unicode.Scalar) {
        guard text.count < Self.limit else { return }
        guard !text.isEmpty || !key.properties.isWhitespace else { return }
        apply(engine?.handle(key) ?? .passThrough, key: key)
    }

    public mutating func backspace() {
        guard !text.isEmpty else { return }
        text.removeLast()
        engine?.backspace()
    }

    /// The request, with its last word ended.
    public mutating func finished() -> String {
        if let action = engine?.endWord() { apply(action, key: nil) }
        return text.trimmingCharacters(in: .whitespaces)
    }

    public mutating func clear() {
        text = ""
        engine?.reset()
    }

    private mutating func apply(_ action: Action, key: Unicode.Scalar?) {
        var scalars = Array(text.unicodeScalars)
        switch action {
        case .passThrough: if let key { scalars.append(key) }
        case .replace(let count, let insert):
            scalars.removeLast(min(count, scalars.count))
            scalars.append(contentsOf: insert)
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        text = String(view)
    }
}
