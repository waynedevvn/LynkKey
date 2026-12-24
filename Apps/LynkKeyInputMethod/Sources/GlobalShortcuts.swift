import AppKit
import Carbon.HIToolbox
import LynkKeyShared

/// The shortcuts that work in any app, with or without a text field (D47). macOS gives a shortcut to
/// the app that registered it without letting it see any other key.
@MainActor
enum GlobalShortcuts {
    private static let jobs: [Shortcuts.Job] = [.translate, .area]
    private static var registered: [EventHotKeyRef] = []
    private static var current: [KeyShortcut?] = []
    private static var observers: [SettingsChangeObserver?] = []
    /// The user is typing a new one in Lynk Key, which must reach that window.
    private static var isPaused = false

    static func start() {
        guard observers.isEmpty else { return }
        var pressed = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                var id = EventHotKeyID()
                GetEventParameter(
                    event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
                let index = Int(id.id)
                MainActor.assumeIsolated { GlobalShortcuts.press(index) }
                return noErr
            }, 1, &pressed, nil, nil)
        let store = SettingsStore.inputMethod
        observers = [
            store.observeChanges { MainActor.assumeIsolated { update() } },
            store.observeRecording(true) { MainActor.assumeIsolated { pause(true) } },
            store.observeRecording(false) { MainActor.assumeIsolated { pause(false) } },
        ]
        update()
    }

    // MARK: - Keys of what is suggested

    /// The keys of what is suggested, while it is shown. A page in Chromium gets a key the input method
    /// has used when the text it puts in takes the place of other text, and Tab then moves the
    /// focus away (`keyEvent:wasKeyEquivalent:`); it does not get a shortcut.
    enum HeldKey: Int, CaseIterable {
        case tab = 100
        case escape, up, down, enter

        fileprivate var code: Int {
            switch self {
            case .tab: kVK_Tab
            case .escape: kVK_Escape
            case .up: kVK_UpArrow
            case .down: kVK_DownArrow
            case .enter: kVK_Return
            }
        }
    }

    private static var held: [EventHotKeyRef] = []

    /// A key that cannot be held still comes to the controller.
    static func hold(_ keys: [HeldKey]) {
        release()
        for key in keys {
            var new: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(key.code), 0,
                EventHotKeyID(signature: 0x4C59_4E4B, id: UInt32(key.rawValue)),
                GetApplicationEventTarget(), 0, &new)
            if let new { held.append(new) }
            if status != noErr { settingsLogger.error("event=key-not-held status=\(status)") }
        }
    }

    static func release() {
        for key in held { UnregisterEventHotKey(key) }
        held = []
    }

    fileprivate static func press(_ index: Int) {
        switch HeldKey(rawValue: index) {
        case .tab, .enter: return WritingWatch.take()
        case .up: return WritingWatch.choose(-1)
        case .down: return WritingWatch.choose(1)
        case .escape:
            _ = WritingWatch.refuse()
            return
        case nil: break
        }
        guard jobs.indices.contains(index) else { return }
        RefineLink.ask(jobs[index] == .area ? .readScreen : .readSelection)
    }

    private static func pause(_ isOn: Bool) {
        isPaused = isOn
        update()
        guard isOn else { return }
        // The window may have gone without a word.
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
            MainActor.assumeIsolated { if isPaused { pause(false) } }
        }
    }

    private static func update() {
        let shortcuts = SettingsStore.inputMethod.load().shortcuts
        let wanted = jobs.map { isPaused ? nil : shortcuts[$0] }
        guard wanted != current else { return }
        current = wanted
        for key in registered { UnregisterEventHotKey(key) }
        registered = []
        for (index, shortcut) in wanted.enumerated() {
            guard let shortcut else { continue }
            var key: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(shortcut.keyCode), carbon(shortcut.flags),
                EventHotKeyID(signature: 0x4C59_4E4B, id: UInt32(index)),
                GetApplicationEventTarget(), 0, &key)
            if let key { registered.append(key) }
            if status != noErr { settingsLogger.error("event=shortcut-refused status=\(status)") }
        }
    }

    private static func carbon(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        let pairs: [(NSEvent.ModifierFlags, Int)] = [
            (.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey),
        ]
        return pairs.filter { flags.contains($0.0) }.reduce(0) { $0 | UInt32($1.1) }
    }
}
