import AppKit
import Carbon
import LynkKeyInputMethodCore
import LynkKeyShared
import SwiftUI

/// Lynk Key's own icon in the menu bar and the panel it opens. The system draws the input menu and
/// takes only plain titles from an input method, so what is switched often is here instead.
@MainActor
final class MenuBarPanel: NSObject {
    static let shared = MenuBarPanel()

    /// Nil while the system shows its input menu: never two icons for one thing.
    private var item: NSStatusItem?

    private func makeItem() -> NSStatusItem {
        // A new icon goes to the far left, which on a full menu bar is behind the notch. AppKit reads
        // its place, counted from the right edge, from here, and forgets it when an icon goes.
        let name = "LynkKey"
        let place = "NSStatusItem Preferred Position \(name)"
        if UserDefaults.standard.object(forKey: place) == nil {
            UserDefaults.standard.set(Self.place ?? 330, forKey: place)
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = name
        item.button?.setAccessibilityLabel("Lynk Key")
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        return item
    }

    /// Where the user has put the icon, kept over the times it is away.
    private static var place: Double? {
        get { UserDefaults.standard.object(forKey: "MenuBarIconPlace") as? Double }
        set { UserDefaults.standard.set(newValue, forKey: "MenuBarIconPlace") }
    }

    private func removeItem() {
        guard let item else { return }
        Self.place =
            UserDefaults.standard.object(forKey: "NSStatusItem Preferred Position LynkKey")
            as? Double
        NSStatusBar.system.removeStatusItem(item)
        self.item = nil
    }
    private let state = MenuBarState()
    private lazy var panel = FloatingPanel(
        MenuBarView(
            state: state, read: { [weak self] in self?.read($0) },
            openSettings: { [weak self] in self?.openSettings() },
            update: { [weak self] in self?.openUpdate() }, quit: { [weak self] in self?.quit() }))
    private var isOpen = false
    private var press = IconClick()
    /// The middle of its top edge.
    private var top = CGPoint.zero
    private var clicks: Any?
    private let systemMenu = SystemInputMenu(defaults: SettingsStore.inputMethod.defaults)
    /// Tells when the user shows or hides that menu ("Show Input menu in menu bar").
    private let systemMenuChanges = UserDefaults(suiteName: SystemInputMenu.domain)
    private var settingsChanges: SettingsChangeObserver?
    /// The process is about to end: the system's menu is back and stays.
    private var isLeaving = false

    private override init() {
        super.init()
        update()
        systemMenuChanges?.addObserver(self, forKeyPath: SystemInputMenu.key, context: nil)
        settingsChanges = SettingsStore.inputMethod.observeChanges {
            MainActor.assumeIsolated { MenuBarPanel.shared.update() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(loggingOut), name: NSWorkspace.willPowerOffNotification,
            object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(update),
            name: .init(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil)
        #if DEBUG
            // Shows the panel without the mouse, for captures.
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(toggle),
                name: .init("com.waynedevvn.lynkkey.debug.panel"), object: nil)
            for (name, english) in [("english", true), ("vietnamese", false)] {
                DistributedNotificationCenter.default().addObserver(
                    forName: .init("com.waynedevvn.lynkkey.debug.\(name)"), object: nil,
                    queue: .main
                ) { [state] _ in MainActor.assumeIsolated { state.use(english: english) } }
            }
        #endif
    }

    /// Puts Lynk Key's icon in the place of the system's menu, or takes it away.
    @objc private func update() {
        guard !isLeaving else { return }
        let own = Bundle.main.bundleIdentifier ?? ""
        if SettingsStore.inputMethod.load().ownMenuBarIcon, !SystemInputMenu.isNeeded(besides: own)
        {
            systemMenu.hide()
        } else {
            systemMenu.giveBack()
        }
        showSource()
    }

    // MARK: - Chat suggestions

    private let notice = AnchoredPopover()
    private var notices = 0
    /// How long the notice stays, in seconds: it is read away from where the user was writing.
    private static let noticeLife: TimeInterval = 7

    /// The user turned the suggestions off where they appear; says where to turn them on again.
    func turnChatsOff() {
        state.change { $0.suggestVersions = false }
        close()
        let place = iconPlace
        let view = ChatsAreOffView(hasIcon: place != nil) { [weak self] in
            self?.state.change { $0.suggestVersions = true }
            self?.notice.close()
        }
        let area = NSScreen.main?.visibleFrame ?? .infinite
        notice.show(
            view, at: place ?? CGRect(x: area.maxX - 60, y: area.maxY, width: 1, height: 1))
        notices += 1
        let number = notices
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.noticeLife) { [weak self] in
            MainActor.assumeIsolated { if self?.notices == number { self?.notice.close() } }
        }
    }

    private var iconPlace: CGRect? {
        guard let button = item?.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    /// Before this process ends. macOS starts it only once a source of Lynk Key is selected, so
    /// after a login with another keyboard only the system's menu would lead back.
    func leave() {
        isLeaving = true
        systemMenu.giveBack()
    }

    @objc private func loggingOut() {
        leave()
        // Another app may have stopped the logout.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
            MainActor.assumeIsolated {
                self.isLeaving = false
                self.update()
            }
        }
    }

    private func systemMenuChanged() {
        // Shown again, and not by Lynk Key, which forgets first: the user wants that one.
        if systemMenu.isVisible, systemMenu.isHiddenByLynkKey {
            systemMenu.forget()
            state.change { $0.ownMenuBarIcon = false }
        }
        showSource()
    }

    /// The language in use, as the system's input menu shows it, so that one icon is enough; the mark
    /// of the app while a source of another keyboard is in use.
    private func showSource() {
        guard !systemMenu.isVisible else { return removeItem() }
        let item = item ?? makeItem()
        self.item = item
        state.reload()
        let image =
            switch state.source {
            case .vietnamese: Self.letter("V")
            case .english: Self.letter("E")
            case .other: Self.glyph
            }
        item.button?.image = state.hasUpdate ? Self.dotted(image) : image
        item.button?.setAccessibilityLabel(
            state.hasUpdate
                ? String(localized: "Lynk Key, new version available") : "Lynk Key")
    }

    nonisolated override func observeValue(
        forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.systemMenuChanged() } }
    }

    @objc private func toggle() {
        if isOpen { return close() }
        let time = NSApp.currentEvent?.timestamp ?? ProcessInfo.processInfo.systemUptime
        if press.opens(at: time) { open() }
    }

    /// From the input menu: under the pointer, which is where that menu was.
    func openAtPointer() {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        guard let screen else { return }
        open(
            under: CGRect(x: pointer.x, y: screen.visibleFrame.maxY, width: 0, height: 0),
            on: screen)
    }

    private func open() {
        guard let button = item?.button, let place = iconPlace else { return }
        notice.close()
        open(under: place, on: button.window?.screen)
        button.highlight(true)
    }

    private func open(under place: CGRect, on screen: NSScreen?) {
        close()
        state.reload()
        // Nothing here works while another keyboard is in use, and nothing would say so.
        if state.source == .other { state.useLast() }
        let size = MenuBarView.size(hasUpdate: state.hasUpdate)
        let area = (screen ?? NSScreen.main)?.visibleFrame ?? .infinite
        let x = min(max(place.midX - size.width / 2, area.minX + 6), area.maxX - size.width - 6)
        let frame = CGRect(
            x: x, y: place.minY - 6 - size.height, width: size.width, height: size.height)
        top = CGPoint(x: frame.midX, y: frame.maxY)
        panel.show(
            MenuBarView(
                state: state, read: { [weak self] in self?.read($0) },
                openSettings: { [weak self] in self?.openSettings() },
                update: { [weak self] in self?.openUpdate() },
                quit: { [weak self] in self?.quit() }),
            in: frame.insetBy(dx: -MenuBarView.margin, dy: -MenuBarView.margin),
            from: UnitPoint(x: (place.midX - frame.minX) / size.width, y: 0))
        isOpen = true
        // Clicks in other apps; those in the panel do not come here.
        clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] event in
            let time = event.timestamp
            MainActor.assumeIsolated {
                if self?.press.closes(at: time) == true { self?.close() }
            }
        }
    }

    private func close() {
        guard isOpen else { return }
        isOpen = false
        item?.button?.highlight(false)
        if let clicks { NSEvent.removeMonitor(clicks) }
        clicks = nil
        panel.hide()
    }

    private func read(_ message: RefineMessage) {
        close()
        if case .readCopied = message {
            RefineLink.ask(.readCopied(under: top))
        } else {
            RefineLink.ask(message)
        }
    }

    private func openSettings() {
        close()
        HostApp.open(logger: settingsLogger)
    }

    private func openUpdate() {
        close()
        UpdateWatch.open()
    }

    /// The user is done with Lynk Key for now: another keyboard is chosen, as macOS starts this process
    /// again for a source of Lynk Key. Choosing that source, or opening the app, brings it back.
    private func quit() {
        close()
        if let layout = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue() {
            let status = TISSelectInputSource(layout)
            settingsLogger.notice("event=panel-quit select-layout=\(status)")
        }
        // The refine helper hears it too, and quits.
        InputMethodLifecycle.requestQuit(
            inputMethodBundleID: Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod")
        end()
    }

    /// Ends this process once the words being typed are in their apps.
    func end() {
        leave()
        NotificationCenter.default.post(name: .lynkKeyQuitRequested, object: nil)
        // Next turn of the run loop, so the controllers' commits reach the clients first.
        DispatchQueue.main.async {
            #if DEBUG
                PerfLog.drainIfStarted(.quit)
            #endif
            exit(0)
        }
    }

    /// A letter cut out of a key, in the measures of the system's own.
    static func letter(_ letter: String) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 16), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).fill()
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            let text = NSAttributedString(
                string: letter,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 12, weight: .bold),
                    .foregroundColor: NSColor.black,
                ])
            let size = text.size()
            text.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
            return true
        }
        image.isTemplate = true
        return image
    }

    /// With a dot at the upper right corner: a new version is out. In the colour of the icon, as the
    /// menu bar draws it on any desktop picture.
    static func dotted(_ icon: NSImage) -> NSImage {
        let dot: CGFloat = 6
        let size = NSSize(width: icon.size.width + 3, height: icon.size.height + 4)
        let image = NSImage(size: size, flipped: false) { rect in
            icon.draw(at: NSPoint(x: 0, y: 2), from: .zero, operation: .sourceOver, fraction: 1)
            let place = NSRect(x: rect.maxX - dot, y: rect.maxY - dot, width: dot, height: dot)
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSBezierPath(ovalIn: place.insetBy(dx: -1.5, dy: -1.5)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSBezierPath(ovalIn: place).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    /// The mark of the app's icon: a key with an L and its accent cut out.
    private static let glyph: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let unit = 16.0 / 672
            func p(_ x: Double, _ y: Double) -> NSPoint {
                NSPoint(x: (x - 176) * unit + 1, y: (y - 176) * unit + 1)
            }
            let path = NSBezierPath(
                roundedRect: NSRect(x: 1, y: 1, width: 16, height: 16), xRadius: 4.6, yRadius: 4.6)
            path.fill()
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            for (points, width) in [
                ([p(398, 374), p(398, 664), p(630, 664)], 112.0),
                ([p(560, 398), p(646, 306)], 84.0),
            ] {
                let line = NSBezierPath()
                line.move(to: points[0])
                for point in points.dropFirst() { line.line(to: point) }
                line.lineWidth = width * unit
                line.lineCapStyle = .round
                line.lineJoinStyle = .round
                line.stroke()
            }
            return true
        }
        image.isTemplate = true
        return image
    }()
}

/// What the panel shows and changes: the shared settings and the source in use.
@MainActor
@Observable
final class MenuBarState {
    private(set) var settings = LynkKeySettings.defaults
    enum Source { case vietnamese, english, other }
    private(set) var source = Source.other
    var hasUpdate = false

    func reload() {
        hasUpdate = UpdateWatch.hasUpdate
        settings = SettingsStore.inputMethod.load()
        let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        let id = current.flatMap(Self.id) ?? ""
        let own = Bundle.main.bundleIdentifier ?? ""
        source = id == own + ".en" ? .english : id == own + ".vi" ? .vietnamese : .other
        if source != .other {
            UserDefaults.standard.set(source == .english, forKey: Self.lastWasEnglish)
        }
    }

    func change(_ edit: (inout LynkKeySettings) -> Void) {
        var new = SettingsStore.inputMethod.load()
        edit(&new)
        SettingsStore.inputMethod.save(new)
        settings = new
    }

    /// The language used before another keyboard was chosen, Vietnamese the first time.
    func useLast() { use(english: UserDefaults.standard.bool(forKey: Self.lastWasEnglish)) }

    private static let lastWasEnglish = "LastSourceWasEnglish"

    /// A source that is off is turned on first: the user asks for it here.
    func use(english: Bool) {
        guard let bundle = Bundle.main.bundleIdentifier else { return }
        let filter = [kTISPropertyInputSourceID as String: bundle + (english ? ".en" : ".vi")]
        func find(_ includeDisabled: Bool) -> TISInputSource? {
            (TISCreateInputSourceList(filter as CFDictionary, includeDisabled)?.takeRetainedValue()
                as? [TISInputSource])?.first
        }
        var source = find(false)
        if source == nil, let off = find(true) {
            let status = TISEnableInputSource(off)
            settingsLogger.notice("event=panel-enable-source status=\(status)")
            source = find(false)
        }
        guard let source, TISSelectInputSource(source) == noErr else { return }
        self.source = english ? .english : .vietnamese
    }

    private static func id(_ source: TISInputSource) -> String? {
        TISGetInputSourceProperty(source, kTISPropertyInputSourceID).map {
            Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
        }
    }
}

/// Large controls in glass groups, after Control Center.
struct MenuBarView: View {
    static func size(hasUpdate: Bool) -> CGSize {
        CGSize(width: 300, height: hasUpdate ? 370 : 320)
    }
    /// Room for the shadow.
    static let margin: CGFloat = 20

    let state: MenuBarState
    let read: (RefineMessage) -> Void
    let openSettings: () -> Void
    let update: () -> Void
    let quit: () -> Void

    var body: some View {
        let settings = state.settings
        let size = Self.size(hasUpdate: state.hasUpdate)
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                language("Tiếng Việt", isOn: state.source == .vietnamese) {
                    state.use(english: false)
                }
                language("English", isOn: state.source == .english) { state.use(english: true) }
            }
            Picker(
                "Typing Method",
                selection: Binding(
                    get: { settings.typingMethod },
                    set: { method in state.change { $0.typingMethod = method } })
            ) {
                // Simple Telex is for few and is chosen in the settings; one who uses it still sees
                // what is on.
                ForEach(
                    LynkKeySettings.TypingMethod.allCases.filter {
                        $0 != .simpleTelex || settings.typingMethod == .simpleTelex
                    }, id: \.self
                ) { $0.menuTitle.tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.large)
            .modifier(Stretched())
            HStack(alignment: .top, spacing: 0) {
                round(.mistakes, "Mistakes", isOn: settings.checkSpelling) {
                    state.change {
                        $0.checkSpelling.toggle()
                        $0.checkGrammar = $0.checkSpelling
                    }
                }
                round(.nextWords, "Next Words", isOn: settings.suggestNext) {
                    state.change { $0.suggestNext.toggle() }
                }
                round(.rewrite, "In Chats", isOn: settings.suggestVersions) {
                    state.change { $0.suggestVersions.toggle() }
                }
                round(
                    .selection, "Selection", isOn: settings.aiRefine || settings.offersAnywhere
                ) {
                    let isOn = !(settings.aiRefine || settings.offersAnywhere)
                    state.change { ($0.aiRefine, $0.offersAnywhere) = (isOn, isOn) }
                    if isOn { read(.offerAnywhere(isAsked: true)) }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Self.fill, in: Self.group)
            HStack(spacing: 10) {
                translation(.area, "Translate Area", .readScreen)
                translation(.copied, "Copied Text", .readCopied(under: nil))
            }
            HStack(spacing: 10) {
                Button(action: openSettings) {
                    HStack(spacing: 10) {
                        LynkGlyph(settings.aiService == nil ? .thisMac : .service, size: 18)
                        if let service = settings.aiService {
                            Text(verbatim: service.name)
                        } else {
                            Text("AI of This Mac")
                        }
                        Spacer(minLength: 0)
                        Text("Settings").foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .lineLimit(1)
                    .typeface(size: 13, weight: .medium)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(Self.fill, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                Button(action: quit) {
                    Image(systemName: "power").font(.system(size: 14, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .background(Self.fill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(Text("Quit Lynk Key"))
                .accessibilityLabel(Text("Quit Lynk Key"))
            }
            // Last, so that nothing else changes its place.
            if state.hasUpdate { newVersion }
        }
        .foregroundStyle(PanelInk.text)
        .padding(12)
        .frame(width: size.width, height: size.height)
        .panelBackground(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(Self.margin)
        .environment(\.controlActiveState, .key)
    }

    private var newVersion: some View {
        Button(action: update) {
            HStack(spacing: 10) {
                LynkGlyph(.update, size: 18)
                Text("New Version Available")
                Spacer(minLength: 0)
                Text("Update").foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .lineLimit(1)
            .typeface(size: 13, weight: .medium)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Self.fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func translation(
        _ glyph: LynkGlyph.Name, _ name: LocalizedStringKey, _ message: RefineMessage
    ) -> some View {
        Button {
            read(message)
        } label: {
            HStack(spacing: 8) {
                LynkGlyph(glyph, size: 17)
                Text(name).typeface(size: 12.5, weight: .medium).lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(Self.fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private static let fill = AnyShapeStyle(.primary.opacity(0.08))
    private static let group = RoundedRectangle(cornerRadius: 18, style: .continuous)

    private func language(_ name: String, isOn: Bool, _ use: @escaping () -> Void) -> some View {
        Button(action: use) {
            HStack(spacing: 9) {
                Text(verbatim: String(name.prefix(1)) == "T" ? "V" : "E")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(isOn ? .white : .secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        isOn
                            ? AnyShapeStyle(.tint)
                            : AnyShapeStyle(.primary.opacity(0.1)),
                        in: Circle())
                Text(verbatim: name).typeface(size: 13, weight: .semibold)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Self.fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func round(
        _ glyph: LynkGlyph.Name, _ name: LocalizedStringKey, isOn: Bool,
        _ change: @escaping () -> Void
    ) -> some View {
        Button(action: change) {
            VStack(spacing: 6) {
                LynkGlyph(glyph, size: 21, plain: true)
                    .foregroundStyle(isOn ? .white : .secondary)
                    .frame(width: 44, height: 44)
                    .background(
                        isOn
                            ? AnyShapeStyle(.tint)
                            : AnyShapeStyle(.primary.opacity(0.1)),
                        in: Circle())
                Text(name).typeface(size: 11, weight: .medium).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Segments as wide as the panel; before macOS 26 they always are.
private struct Stretched: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) { content.buttonSizing(.flexible) } else { content }
    }
}

extension LynkKeySettings.TypingMethod {
    var menuTitle: Text {
        switch self {
        case .telex: Text("Telex")
        case .vni: Text("VNI")
        case .simpleTelex: Text("Simple Telex")
        }
    }
}
