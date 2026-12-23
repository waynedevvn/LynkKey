import Foundation
import Testing

@testable import LynkKey

/// Text Input Sources in memory. `log` records every call that changes something.
@MainActor
final class FakeTextInputSources: TextInputSources {
    struct Source {
        var entry: InputSourceEntry
        var enabled: Bool
    }
    var all: [Source] = []
    var currentID: String?
    var log: [String] = []
    var order: Order?
    /// False: `enable` returns its status and changes nothing, as macOS may.
    var enableTakesEffect = true
    /// Enabling the parent also stores the mode, as on real Lynk Key
    /// (docs/internal/research/InputMethodInstall.md section 1.1).
    var enableCascadesToMode = true
    var enableStatus: OSStatus = noErr
    /// What `register` makes appear; real Lynk Key shows up only after `enable`.
    var registerAdds: [Source] = []
    var registerStatus: OSStatus = noErr
    /// Stored-list reads after `enable` before macOS stores Lynk Key as enabled, as when the
    /// user clicks Allow later; nil: never.
    var storedAfterReads: Int?
    private var storedReads = 0
    private var enableCalled = false
    /// What macOS has stored as enabled; nil follows the enabled flags.
    var stored: Set<String>?
    /// The user clicks "–" in System Settings: Lynk Key's entries go, stored and listed.
    func userRemovesLynkKey() {
        stored = []
        for i in all.indices where all[i].entry.bundleID == imID { all[i].enabled = false }
        if let currentID, all.first(where: { $0.entry.id == currentID })?.entry.bundleID == imID {
            self.currentID = nil
        }
    }

    func storedEnabledIDs(bundleID: String) -> Set<String> {
        if let storedAfterReads {
            guard enableCalled else { return [] }
            storedReads += 1
            return storedReads > storedAfterReads ? [imID, modeID] : []
        }
        let ids =
            stored
            ?? Set(all.filter { $0.entry.bundleID == bundleID && $0.enabled }.map(\.entry.id))
        return ids.contains(bundleID) ? ids : []
    }

    /// Entries that "–" left behind.
    var leftBehind: Set<String> = []
    func storedEntries(bundleID: String) -> Set<String> {
        let flags = all.filter { $0.entry.bundleID == bundleID && $0.enabled }.map(\.entry.id)
        return storedEnabledIDs(bundleID: bundleID).union(leftBehind).union(stored ?? Set(flags))
    }

    static func lynkkey(enabled: Bool = false) -> [Source] {
        [
            Source(
                entry: InputSourceEntry(id: imID, bundleID: imID, isMode: false, name: "Lynk Key"),
                enabled: enabled),
            Source(
                entry: InputSourceEntry(
                    id: modeID, bundleID: imID, isMode: true, name: "Lynk – Tiếng Việt"),
                enabled: enabled),
        ]
    }
    static let us = Source(
        entry: InputSourceEntry(
            id: "com.apple.keylayout.US", bundleID: "com.apple.keylayout",
            isMode: false, name: "U.S."), enabled: true)

    func register(_ url: URL) -> OSStatus {
        log.append("register")
        order?.log.append("register")
        for s in registerAdds where !all.contains(where: { $0.entry.id == s.entry.id }) {
            all.append(s)
        }
        return registerStatus
    }

    func sources(bundleID: String, includeDisabled: Bool) -> [InputSourceEntry] {
        return all.filter { $0.entry.bundleID == bundleID && (includeDisabled || $0.enabled) }.map(
            \.entry)
    }

    func enable(_ id: String) -> OSStatus {
        enableCalled = true
        log.append("enable \(id)")
        order?.log.append("enable \(id)")
        if enableTakesEffect, let i = all.firstIndex(where: { $0.entry.id == id }) {
            all[i].enabled = true
        }
        if enableTakesEffect, enableCascadesToMode, id == imID,
            let i = all.firstIndex(where: { $0.entry.id == modeID })
        {
            all[i].enabled = true
        }
        if storesParentWithMode, id == modeID,
            let i = all.firstIndex(where: { $0.entry.id == imID })
        {
            all[i].enabled = true
        }
        return enableStatus
    }

    /// Enabling the mode also stores the parent.
    var storesParentWithMode = false

    func current() -> InputSourceEntry? {
        all.first { $0.entry.id == currentID }?.entry
    }

}
