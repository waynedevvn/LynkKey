import AppKit
import SwiftUI

/// The typeface of the text in Lynk Key's own windows: the system's, or the family the user chose
/// (D25).
public struct Typeface: Equatable, Sendable {
    /// Nil for the system's.
    public let family: String?

    public static let system = Typeface(named: "")

    /// - Parameter name: `LynkKeySettings.typeface`.
    public init(named name: String) {
        family = TypefaceChoice.family(chosen: name, isInstalled: Self.isInstalled)
    }

    // MARK: - Fonts

    public func font(size: CGFloat, weight: Font.Weight? = nil) -> Font {
        guard family != nil else { return .system(size: size, weight: weight) }
        return Font(nsFont(size: size, weight: weight ?? .regular) as CTFont)
    }

    /// As large as the system's font of that style.
    public func font(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        guard family != nil else { return .system(style, weight: weight) }
        let size = NSFont.preferredFont(forTextStyle: style.ofAppKit).pointSize
        return font(size: size, weight: weight ?? (style == .headline ? .bold : .regular))
    }

    /// The face of the family nearest to `weight`.
    public func nsFont(size: CGFloat, weight: Font.Weight = .regular) -> NSFont {
        let system = NSFont.systemFont(ofSize: size, weight: weight.ofAppKit)
        guard let family else { return system }
        let traits = [NSFontDescriptor.TraitKey.weight: weight.ofAppKit.rawValue]
        let descriptor = NSFontDescriptor(fontAttributes: [.family: family, .traits: traits])
        return NSFont(descriptor: descriptor, size: size) ?? system
    }

    // MARK: - The fonts of this Mac

    private static func isInstalled(_ family: String) -> Bool {
        NSFontDescriptor(fontAttributes: [.family: family])
            .matchingFontDescriptor(withMandatoryKeys: [.family]) != nil
    }

    /// The families to choose from. Opens every font, so not for the main thread.
    public static func offered() -> [String] {
        let installed = CTFontManagerCopyAvailableFontFamilyNames() as? [String] ?? []
        return TypefaceChoice.offered(installed, writesVietnamese: writesVietnamese)
    }

    static func writesVietnamese(_ family: String) -> Bool {
        let descriptor = NSFontDescriptor(fontAttributes: [.family: family])
        guard let font = NSFont(descriptor: descriptor, size: 13) else { return false }
        let letters = Array(TypefaceChoice.vietnameseLetters.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: letters.count)
        return CTFontGetGlyphsForCharacters(font as CTFont, letters, &glyphs, letters.count)
    }
}

extension Font.Weight {
    fileprivate var ofAppKit: NSFont.Weight {
        switch self {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        default: .regular
        }
    }
}

extension Font.TextStyle {
    fileprivate var ofAppKit: NSFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

// MARK: - Views

private struct TypefaceKey: EnvironmentKey {
    static let defaultValue = Typeface.system
}

extension EnvironmentValues {
    /// Set once where a window begins (`View.rootTypeface`).
    public var typeface: Typeface {
        get { self[TypefaceKey.self] }
        set { self[TypefaceKey.self] = newValue }
    }
}

extension View {
    /// The typeface of a whole window. Text with no font of its own takes it too.
    public func rootTypeface(_ typeface: Typeface) -> some View {
        modifier(ChosenFont(size: .style(.body))).environment(\.typeface, typeface)
    }

    /// For text: a font of the window's typeface. Symbols, keys and monospaced text keep `font`.
    public func typeface(size: CGFloat, weight: Font.Weight? = nil) -> some View {
        modifier(TypefaceFont(size: .points(size), weight: weight))
    }

    public func typeface(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(TypefaceFont(size: .style(style), weight: weight))
    }

    /// For text whose font SwiftUI picks by its place, such as the header of a section: that font
    /// stays while the typeface is the system's.
    public func chosenTypeface(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(ChosenFont(size: .style(style), weight: weight))
    }
}

private enum TextSize {
    case points(CGFloat)
    case style(Font.TextStyle)

    func font(in typeface: Typeface, weight: Font.Weight?) -> Font {
        switch self {
        case .points(let size): typeface.font(size: size, weight: weight)
        case .style(let style): typeface.font(style, weight: weight)
        }
    }
}

private struct TypefaceFont: ViewModifier {
    @Environment(\.typeface) private var typeface
    let size: TextSize
    var weight: Font.Weight?

    func body(content: Content) -> some View {
        content.font(size.font(in: typeface, weight: weight))
    }
}

/// The same views with or without a choice, so that a change keeps their state.
private struct ChosenFont: ViewModifier {
    @Environment(\.typeface) private var typeface
    let size: TextSize
    var weight: Font.Weight?

    func body(content: Content) -> some View {
        let chosen = typeface.family == nil ? nil : size.font(in: typeface, weight: weight)
        return content.transformEnvironment(\.font) { font in
            if let chosen { font = chosen }
        }
    }
}

// MARK: - Following the settings

/// The typeface in the settings, for the panels of a process: an open one changes at once.
@MainActor
@Observable
public final class ChosenTypeface {
    public private(set) var typeface: Typeface
    @ObservationIgnored private var changes: SettingsChangeObserver?

    public init(store: SettingsStore?) {
        typeface = Self.typeface(in: store)
        changes = store?.observeChanges { [weak self] in
            // Delivered on the main queue (observeChanges default).
            MainActor.assumeIsolated { self?.follow(store) }
        }
    }

    private func follow(_ store: SettingsStore?) {
        let new = Self.typeface(in: store)
        if new != typeface { typeface = new }
    }

    private static func typeface(in store: SettingsStore?) -> Typeface {
        Typeface(named: store?.load().typeface ?? "")
    }
}
