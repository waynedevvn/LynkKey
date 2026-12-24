import Foundation
import LynkKeyShared
import Observation
import SwiftUI

// The update part of "Updates & Support" (D7) without Sparkle, which only
// SparkleUpdater.swift imports, so the unit-test package does not link it.

/// Whether this build updates itself (D7): only the official build gets an appcast URL and
/// a public EdDSA key in its Info.plist (project.yml, "Sparkle keys" phase).
enum UpdaterConfiguration {
    /// True when `info` carries an https `SUFeedURL` and a `SUPublicEDKey`; Sparkle refuses an
    /// update it cannot check against the key.
    static func isConfigured(info: [String: Any]?) -> Bool {
        func value(_ key: String) -> String? {
            guard let text = info?[key] as? String else { return nil }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            // An unexpanded build setting is not a value.
            return trimmed.isEmpty || trimmed.contains("$(") ? nil : trimmed
        }
        guard let feed = value("SUFeedURL"), URL(string: feed)?.scheme == "https" else {
            return false
        }
        return value("SUPublicEDKey") != nil
    }

    /// This app's Info.plist.
    static let isConfiguredForThisApp = isConfigured(info: Bundle.main.infoDictionary)
}

/// What the page needs from the updater: Sparkle's `SPUUpdater` in the app
/// (`SparkleUpdaterBackend`), a fake in tests.
@MainActor
protocol UpdaterBackend: AnyObject {
    var canCheckForUpdates: Bool { get }
    var lastUpdateCheckDate: Date? { get }
    var automaticallyChecksForUpdates: Bool { get set }
    /// Sparkle's own windows show the result.
    func checkForUpdates()
    /// Calls `changed` on the main actor whenever one of the three properties changes.
    func observeChanges(_ changed: @escaping @MainActor @Sendable () -> Void)
    /// Makes the updater re-read the allowed channels after the user picked another one.
    func allowedChannelsChanged()
}

// MARK: - Release channel (D7)

/// The release channels of D7. In the appcast a beta item carries Sparkle's channel `beta`;
/// an item without a channel is a stable release, which every channel sees.
enum ReleaseChannel: String, CaseIterable, Sendable {
    case beta
    case stable

    static let betaAppcastChannel = "beta"

    /// The answer to Sparkle's `allowedChannels(for:)`, which always adds the default
    /// (untagged) channel.
    var allowedAppcastChannels: Set<String> {
        switch self {
        case .beta: [Self.betaAppcastChannel]
        case .stable: []
        }
    }
}

/// Where the channel and what the last appcast said are kept; nil means never decided or
/// never read.
@MainActor
protocol ReleaseChannelStore: AnyObject {
    var channel: ReleaseChannel? { get set }
    var stableReleaseExists: Bool? { get set }
}

/// The app's own defaults, not the App Group: the input method never reads them.
@MainActor
final class DefaultsReleaseChannelStore: ReleaseChannelStore {
    static let channelKey = UpdateFeed.channelKey
    static let stableReleaseExistsKey = "LynkKeyStableReleaseExists"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var channel: ReleaseChannel? {
        // An unknown value is decided again at the next load.
        get { defaults.string(forKey: Self.channelKey).flatMap(ReleaseChannel.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: Self.channelKey) }
    }

    var stableReleaseExists: Bool? {
        get { defaults.object(forKey: Self.stableReleaseExistsKey) as? Bool }
        set { defaults.set(newValue, forKey: Self.stableReleaseExistsKey) }
    }
}

/// The release channel (D7) and whether the appcast has a stable release yet, both read
/// from the appcast: a stable release is the unchanged file of a beta.
///
/// Sparkle 2.11.0 passes the unfiltered appcast to `appcastLoaded` before it filters it
/// (`SUAppcastDriver.m`). Until that first load `allowedAppcastChannels` is stable only, which
/// can hide a beta for one check but never offers one to a future Stable user.
@MainActor
@Observable
final class ReleaseChannels {
    /// nil until the first appcast load.
    private(set) var channel: ReleaseChannel?
    /// Whether the last appcast loaded had a stable item; nil before the first load.
    private(set) var stableReleaseExists: Bool?

    @ObservationIgnored private let store: ReleaseChannelStore

    init(store: ReleaseChannelStore) {
        self.store = store
        channel = store.channel
        stableReleaseExists = store.stableReleaseExists
    }

    /// Records a loaded appcast; `itemChannels` holds each item's channel, nil for a stable
    /// release. Only the first load sets the channel (D7).
    func appcastLoaded(itemChannels: [String?]) {
        let exists = itemChannels.contains { $0 == nil }
        if stableReleaseExists != exists {
            stableReleaseExists = exists
            store.stableReleaseExists = exists
        }
        guard channel == nil else { return }
        let first: ReleaseChannel = exists ? .stable : .beta
        channel = first
        store.channel = first
    }

    /// The answer to Sparkle's `allowedChannels(for:)`.
    var allowedAppcastChannels: Set<String> {
        channel?.allowedAppcastChannels ?? []
    }

    /// Stable can be picked only once the appcast has a stable release.
    func canChoose(_ choice: ReleaseChannel) -> Bool {
        choice == .beta || stableReleaseExists == true
    }

    /// The user picked `choice`. True when the channel changed.
    @discardableResult
    func choose(_ choice: ReleaseChannel) -> Bool {
        guard choice != channel, canChoose(choice) else { return false }
        channel = choice
        store.channel = choice
        return true
    }
}

/// The updater's state as the page shows it. Exists only on a build with an updater
/// (`UpdaterConfiguration`); the page hides the update rows when there is none.
@MainActor
@Observable
final class UpdatesModel {
    private(set) var canCheck: Bool
    private(set) var lastCheck: Date?
    /// "Automatically check for updates", stored by Sparkle; the default is
    /// `SUEnableAutomaticChecks` in Info.plist.
    var automaticChecks: Bool {
        didSet {
            guard automaticChecks != oldValue,
                backend.automaticallyChecksForUpdates != automaticChecks
            else { return }
            backend.automaticallyChecksForUpdates = automaticChecks
        }
    }

    /// Shared with Sparkle's delegate, so the page and the updater never disagree.
    let channels: ReleaseChannels

    @ObservationIgnored private let backend: UpdaterBackend
    @ObservationIgnored private var isCheckWanted = false

    init(backend: UpdaterBackend, channels: ReleaseChannels) {
        self.backend = backend
        self.channels = channels
        canCheck = backend.canCheckForUpdates
        lastCheck = backend.lastUpdateCheckDate
        automaticChecks = backend.automaticallyChecksForUpdates
        backend.observeChanges { [weak self] in self?.reload() }
    }

    func checkForUpdates() {
        guard backend.canCheckForUpdates else { return }
        backend.checkForUpdates()
    }

    /// The user asked before this app was open. Sparkle may be reading the feed by itself then, and
    /// allows a check only after that.
    func checkWhenAllowed() {
        isCheckWanted = !backend.canCheckForUpdates
        checkForUpdates()
    }

    /// The channel in use.
    /// SwiftUI may read a binding off the main thread, where a closure made on it traps: only
    /// key-path bindings are used.
    /// Beta before the first appcast load, when the row is hidden.
    var channel: ReleaseChannel {
        get { channels.channel ?? .beta }
        set { chooseChannel(newValue) }
    }

    /// `channel` as the window asks it.
    var getsEarlyVersions: Bool {
        get { channel == .beta }
        set { channel = newValue ? .beta : .stable }
    }

    func chooseChannel(_ choice: ReleaseChannel) {
        guard channels.choose(choice) else { return }
        backend.allowedChannelsChanged()
    }

    /// Reads the backend again after a change it reported.
    func reload() {
        canCheck = backend.canCheckForUpdates
        lastCheck = backend.lastUpdateCheckDate
        if automaticChecks != backend.automaticallyChecksForUpdates {
            automaticChecks = backend.automaticallyChecksForUpdates
        }
        if isCheckWanted, canCheck {
            isCheckWanted = false
            backend.checkForUpdates()
        }
    }

    /// "Last checked: today at 9:41" (artboard SettingsAbout), or "Not checked yet" before
    /// Sparkle has a date (N5).
    static func lastCheckLine(
        _ date: Date?, now: Date = Date(), calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        guard let date else { return String(localized: "Not checked yet") }
        return String(
            localized: "Last checked: \(when(date, now: now, calendar: calendar, locale: locale))")
    }

    /// "today at 9:41", "yesterday at 9:41", else the date "at" the time, in `locale`. Not
    /// `DateFormatter.doesRelativeDateFormatting`: its Vietnamese style puts the time first
    /// ("9:41 Hôm nay").
    static func when(_ date: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let time = date.formatted(
            Date.FormatStyle(
                date: .omitted, time: .shortened, locale: locale, calendar: calendar,
                timeZone: calendar.timeZone))
        if calendar.isDate(date, inSameDayAs: now) {
            return String(localized: "today at \(time)")
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
            calendar.isDate(date, inSameDayAs: yesterday)
        {
            return String(localized: "yesterday at \(time)")
        }
        let day = date.formatted(
            Date.FormatStyle(
                date: .abbreviated, time: .omitted, locale: locale, calendar: calendar,
                timeZone: calendar.timeZone))
        return String(localized: "\(day) at \(time)")
    }
}

extension EnvironmentValues {
    /// The updater of the official build; nil on every other build (D7).
    @Entry var updates: UpdatesModel?
}
