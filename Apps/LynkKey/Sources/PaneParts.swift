import AppKit
import SwiftUI

// The parts every page of the Settings window is made of, after System Settings: a tile with a
// symbol, the card that opens a page, and choices shown as pictures.

/// A white symbol on a tile lit from above, as the icons of System Settings. Drawn as an image
/// that is no template, so the sidebar's vibrancy does not wash it out.
struct SymbolTile: View {
    let symbol: String
    let color: NSColor
    var size: CGFloat = 20

    var body: some View {
        Image(nsImage: Self.image(symbol, color, size))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @MainActor private static var cache: [String: NSImage] = [:]

    @MainActor private static func image(_ symbol: String, _ color: NSColor, _ size: CGFloat)
        -> NSImage
    {
        let name = "\(symbol) \(color) \(size)"
        if let image = cache[name] { return image }
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let shape = NSBezierPath(
                roundedRect: rect, xRadius: size * 0.25, yRadius: size * 0.25)
            let light = color.blended(withFraction: 0.18, of: .white) ?? color
            NSGradient(starting: color, ending: light)?.draw(in: shape, angle: 90)
            let style = NSImage.SymbolConfiguration(pointSize: size * 0.56, weight: .medium)
                .applying(.init(paletteColors: [.white]))
            guard
                let glyph = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                    .withSymbolConfiguration(style)
            else { return true }
            let scale = min(1, size * 0.7 / max(glyph.size.width, glyph.size.height))
            let fitted = CGSize(width: glyph.size.width * scale, height: glyph.size.height * scale)
            glyph.draw(
                in: CGRect(
                    x: rect.midX - fitted.width / 2, y: rect.midY - fitted.height / 2,
                    width: fitted.width, height: fitted.height))
            return true
        }
        image.isTemplate = false
        cache[name] = image
        return image
    }
}

/// The card that opens a page, as Bluetooth's: what it is about, and the switch for all of it when
/// there is one.
struct PaneHeader<Trailing: View>: View {
    let section: SettingsSection
    let summary: Text
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            SymbolTile(symbol: section.symbol, color: section.tileColor, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(section.title)
                Subtitle(summary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            trailing
        }
        .layoutProbe("firstRow")
    }
}

extension PaneHeader where Trailing == EmptyView {
    init(_ section: SettingsSection, _ summary: Text) {
        self.init(section: section, summary: summary) { EmptyView() }
    }
}

/// One of a few choices at the end of a row, as a picture with its name below; the chosen one has a
/// ring, as Light and Dark in System Settings, whose measures these are.
struct PictureChoice<Value: Hashable, Picture: View>: View {
    let value: Value
    @Binding var selection: Value
    let title: Text
    @ViewBuilder var picture: Picture

    private var isChosen: Bool { value == selection }

    var body: some View {
        Button {
            selection = value
        } label: {
            VStack(spacing: 2) {
                picture
                    .frame(width: 74, height: 44)
                    .background(.fill.tertiary, in: Self.shape(5))
                    .padding(3)
                    .overlay {
                        Self.shape(8).strokeBorder(Color.accentColor, lineWidth: 3)
                            .opacity(isChosen ? 1 : 0)
                    }
                title
                    .font(.system(size: 11, weight: isChosen ? .semibold : .regular))
                    .foregroundStyle(isChosen ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }

    private static func shape(_ corner: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
    }
}

/// The button that opens the details of a row.
struct DetailsButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "info.circle").font(.system(size: 17)).foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Details"))
        .help(Text("Details"))
    }
}

/// A row that opens another page.
struct PageLink<Value: View>: View {
    let title: Text
    let section: SettingsSection
    @ViewBuilder var value: Value
    @Environment(\.showSettingsSection) private var show

    var body: some View {
        Button {
            show(section)
        } label: {
            HStack(spacing: 6) {
                title.frame(maxWidth: .infinity, alignment: .leading)
                value.foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension EnvironmentValues {
    /// Shows another page of the Settings window.
    @Entry var showSettingsSection: @MainActor @Sendable (SettingsSection) -> Void = { _ in }
}
