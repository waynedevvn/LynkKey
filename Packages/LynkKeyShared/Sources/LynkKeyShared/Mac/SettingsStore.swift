import Foundation
import notify
import os

/// Reads and writes `LynkKeySettings` in the App Group suite that the host app and the input
/// method share, and announces changes with a Darwin notification.
///
/// Settings are one JSON value under `settingsKey`, written in one `set` call, so a reader
/// never sees half of a change.
public struct SettingsStore: @unchecked Sendable {
    // @unchecked: `UserDefaults` is documented as thread-safe.

    /// Info.plist key, in both bundles, of the App Group identifier (project.yml,
    /// `APP_GROUP_ID`).
    public static let appGroupInfoKey = "LynkKeyAppGroupIdentifier"
    public static let settingsKey = "settings"

    public let defaults: UserDefaults
    /// Posted after every `save`; it carries no payload, so observers call `load()`.
    public let changeNotificationName: String

    /// `suiteName` names the notification, so installations with different App Groups never
    /// hear each other.
    public init(defaults: UserDefaults, suiteName: String) {
        self.defaults = defaults
        self.changeNotificationName = SettingsStore.changeNotificationName(suiteName: suiteName)
    }

    public static func changeNotificationName(suiteName: String) -> String {
        suiteName + ".settingsDidChange"
    }

    /// The App Group identifier in `bundle`'s Info.plist; nil when missing or unexpanded.
    public static func appGroupIdentifier(in bundle: Bundle = .main) -> String? {
        guard let value = bundle.object(forInfoDictionaryKey: appGroupInfoKey) as? String,
            !value.isEmpty, !value.contains("$(")
        else { return nil }
        return value
    }

    /// The store of `bundle`'s App Group; nil when there is none or it cannot be opened.
    public static func appGroup(bundle: Bundle = .main) -> SettingsStore? {
        guard let suite = appGroupIdentifier(in: bundle),
            let defaults = UserDefaults(suiteName: suite)
        else { return nil }
        return SettingsStore(defaults: defaults, suiteName: suite)
    }

    /// Current settings; D15 defaults when nothing was saved or the data is unreadable.
    /// Unreadable data is a fault: the user's settings are ignored until the next save.
    public func load() -> LynkKeySettings {
        guard let data = defaults.data(forKey: SettingsStore.settingsKey) else { return .defaults }
        do {
            return try JSONDecoder().decode(LynkKeySettings.self, from: data)
        } catch {
            Self.logOnce(.decodeFailed, error)
            return .defaults
        }
    }

    /// Writes `settings` and posts the change; an encoding failure keeps the saved settings.
    public func save(_ settings: LynkKeySettings) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data: Data
        do {
            data = try encoder.encode(settings)
        } catch {
            Self.logOnce(.encodeFailed, error)
            return
        }
        defaults.set(data, forKey: SettingsStore.settingsKey)
        postChange()
    }

    /// What the user chose in the menu bar or beside a text that only the app can do.
    public enum Wish: String, Sendable {
        case addService = "AddServiceAskedAt"
        case update = "UpdateAskedAt"
    }

    /// Before the app is opened.
    public func ask(for wish: Wish, at now: Date = .now) {
        defaults.set(now, forKey: wish.rawValue)
    }

    /// The app, once it is in front: whether that was just asked. True only once.
    public func take(_ wish: Wish, at now: Date = .now) -> Bool {
        guard let asked = defaults.object(forKey: wish.rawValue) as? Date else { return false }
        defaults.removeObject(forKey: wish.rawValue)
        return abs(now.timeIntervalSince(asked)) < 30
    }

    enum Fault: String, Sendable {
        case decodeFailed = "settings-decode-failed"
        case encodeFailed = "settings-encode-failed"
    }

    /// Both processes load at every activation or change notification, so each fault is
    /// logged once per process (D8).
    static let faults = OnceGate<Fault>()
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LynkKeyShared",
        category: "settings")

    /// Logs the error's domain and code only: a decoding error's description quotes the data.
    private static func logOnce(_ fault: Fault, _ error: Error) {
        guard faults.firstTime(fault) else { return }
        let ns = error as NSError
        logger.error(
            "event=\(fault.rawValue, privacy: .public) domain=\(ns.domain, privacy: .public) code=\(ns.code, privacy: .public)"
        )
    }

    /// A Darwin notification reaches every process, the sandboxed input method included.
    public func postChange() {
        notify_post(changeNotificationName)
    }

    /// The user begins to type a new shortcut, or is done: until then no shortcut does its job.
    public func postRecording(_ isOn: Bool) { notify_post(recordingName(isOn)) }

    public func observeRecording(
        _ isOn: Bool, _ handler: @escaping @Sendable () -> Void
    ) -> SettingsChangeObserver? {
        SettingsChangeObserver(name: recordingName(isOn), queue: .main, handler: handler)
    }

    private func recordingName(_ isOn: Bool) -> String {
        changeNotificationName + (isOn ? ".recordingBegan" : ".recordingEnded")
    }

    /// Calls `handler` on `queue` after each change while the returned object lives; nil
    /// when the system refuses the registration.
    public func observeChanges(
        on queue: DispatchQueue = .main,
        _ handler: @escaping @Sendable () -> Void
    ) -> SettingsChangeObserver? {
        SettingsChangeObserver(name: changeNotificationName, queue: queue, handler: handler)
    }
}

/// Calls a handler whenever the Darwin notification `name` is posted, by any process.
/// Observation stops when the object is released.
public final class SettingsChangeObserver: Sendable {
    public let name: String
    private let token: Int32

    init?(name: String, queue: DispatchQueue, handler: @escaping @Sendable () -> Void) {
        var token: Int32 = 0
        let status = notify_register_dispatch(name, &token, queue) { _ in handler() }
        guard status == NOTIFY_STATUS_OK else { return nil }
        self.name = name
        self.token = token
    }

    deinit {
        notify_cancel(token)
    }
}
