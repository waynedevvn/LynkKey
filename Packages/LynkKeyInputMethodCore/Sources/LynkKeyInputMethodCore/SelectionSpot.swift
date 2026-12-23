import CoreGraphics

/// Where the button of selected text stands: by the end of the selection, over none of it.
public enum SelectionSpot: Equatable {
    /// On the last line, right after the text that ends at the right edge of this rectangle.
    case onLine(CGRect)
    /// Under the end of the selection, as more text follows it on its line.
    case underEnd(CGPoint)
    /// Over the first line, which starts at this rectangle: where the last one is, is not told.
    case overStart(CGRect)

    /// In an app that tells where each character is.
    ///
    /// - Parameters:
    ///   - last: the last selected character.
    ///   - next: the character after it, or nil when there is none.
    public init(last: CGRect, next: CGRect?) {
        let follows = next.map { abs($0.midY - last.midY) < last.height / 2 && $0.width > 1 }
        self =
            follows == true
            ? .underEnd(CGPoint(x: last.maxX, y: last.minY)) : .onLine(last)
    }

    /// In Chromium, which tells only where the selection began.
    ///
    /// - Parameters:
    ///   - start: the caret where the selection began.
    ///   - length: how many UTF-16 units are selected.
    ///   - pointer: where the mouse went up, or nil when keys selected the text.
    ///   - clicks: two or more select a word or a paragraph, wherever in it the pointer is.
    ///   - endsText: nothing follows the selection.
    ///   - right: the right edge of the window.
    public init(
        start: CGRect, length: Int, pointer: CGPoint?, clicks: Int, endsText: Bool, right: CGFloat
    ) {
        // The text ends about here if it is all on one line. Neither the text (D46) nor the font
        // is read, so that is near, not exact.
        let end = start.minX + CGFloat(length) * start.height * 0.37
        guard let pointer else {
            self = .overStart(start)
            return
        }
        let isOnLine = abs(pointer.y - start.midY) < start.height
        if clicks >= 2 {
            guard isOnLine, end < right else {
                self = .overStart(start)
                return
            }
            self.init(x: end, line: start, endsText: endsText)
        } else if isOnLine {
            let x = pointer.x < start.minX ? start.minX : min(pointer.x, end)
            self.init(x: x, line: start, endsText: endsText)
        } else if pointer.y > start.midY {
            // Selected upwards: it ends where it began.
            self.init(x: start.minX, line: start, endsText: endsText)
        } else {
            let line = CGRect(
                x: pointer.x, y: pointer.y - start.height / 2, width: 0, height: start.height)
            self.init(x: pointer.x, line: line, endsText: endsText)
        }
    }

    private init(x: CGFloat, line: CGRect, endsText: Bool) {
        self =
            endsText
            ? .onLine(CGRect(x: x, y: line.minY, width: 0, height: line.height))
            : .underEnd(CGPoint(x: x, y: line.minY))
    }
}
