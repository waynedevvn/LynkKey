import AppKit
import SwiftUI

/// Copies `text`, and shows that it did.
public struct CopyButton: View {
    private let text: String
    private let done: () -> Void
    @State private var hasCopied = false

    /// - Parameter done: called once it is copied, for `tellsCopies`.
    public init(text: String, done: @escaping () -> Void) {
        self.text = text
        self.done = done
    }

    public var body: some View {
        PanelTool(hasCopied ? .copied : .copy, Text(hasCopied ? "Copied" : "Copy")) {
            guard Clipboard.put(text) else { return }
            hasCopied = true
            done()
        }
        .onChange(of: text) { hasCopied = false }
    }
}

@MainActor
public enum Clipboard {
    /// - Returns: whether it is there now.
    @discardableResult
    public static func put(_ text: String) -> Bool {
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(text, forType: .string)
    }
}

extension View {
    /// Says so over the foot of a panel for a moment, each time `copies` grows.
    public func tellsCopies(_ copies: Int) -> some View { modifier(CopiedNotice(copies: copies)) }
}

private struct CopiedNotice: ViewModifier {
    let copies: Int
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) { if isShown { notice } }
            .animation(.easeOut(duration: 0.18), value: isShown)
            .task(id: copies) {
                guard copies > 0 else { return }
                isShown = true
                AccessibilityNotification.Announcement(String(localized: "Copied")).post()
                try? await Task.sleep(for: .seconds(1.6))
                if !Task.isCancelled { isShown = false }
            }
    }

    private var notice: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text("Copied")
        }
        .typeface(size: 13, weight: .medium)
        .padding(.horizontal, 13)
        .frame(height: 30)
        .panelBackground(Capsule())
        .padding(.bottom, 12)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}
