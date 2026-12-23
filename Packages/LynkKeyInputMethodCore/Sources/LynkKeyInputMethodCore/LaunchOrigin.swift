/// Who started the input method process: the user opening the bundle, or the system to
/// serve typing.
///
/// The bundle is `LSBackgroundOnly`, so a user launch would show nothing: it opens the host
/// app instead. A launch the signals cannot tell apart counts as a system launch and keeps
/// running. The signals of each launch path are in Architecture.md, "Khởi chạy bộ gõ".
public enum LaunchOrigin: String, Equatable, Sendable {
    case user
    case system
}

/// The launch Apple event as seen in `applicationDidFinishLaunching`.
public struct LaunchEvent: Equatable, Sendable {
    /// `kCoreEventClass` ('aevt').
    static let coreEventClass: UInt32 = 0x6165_7674
    /// `kAEOpenApplication` ('oapp').
    public static let openApplication: UInt32 = 0x6F61_7070

    /// nil: no current Apple event.
    public internal(set) var eventClass: UInt32?
    public internal(set) var eventID: UInt32?
    /// `keySenderPIDAttr` of the event; nil if missing.
    var senderPID: Int32?

    public init(eventClass: UInt32?, eventID: UInt32?, senderPID: Int32?) {
        self.eventClass = eventClass
        self.eventID = eventID
        self.senderPID = senderPID
    }

    /// The sender as a fixed word for the log (D8).
    public func senderKind(ownPID: Int32) -> String {
        guard let senderPID else { return "none" }
        return senderPID == ownPID ? "self" : "other"
    }
}

public enum LaunchPolicy {
    /// Reopen events this soon after launch are ignored, in case the system asks twice while
    /// the process starts (not observed).
    static let reopenSettleSeconds: Double = 1

    /// User only for a real "open application" event sent by another process; AppKit makes
    /// one up with the process itself as sender when the system launches it.
    public static func origin(of event: LaunchEvent, ownPID: Int32) -> LaunchOrigin {
        guard event.eventClass == LaunchEvent.coreEventClass,
            event.eventID == LaunchEvent.openApplication,
            let sender = event.senderPID, sender > 0, sender != ownPID
        else { return .system }
        return .user
    }

    /// Reopen (the user opened the bundle while this process runs): open the host app,
    /// unless it comes right after launch. Never quits: this process may be serving typing.
    public static func opensHostAppOnReopen(secondsSinceLaunch: Double?) -> Bool {
        guard let secondsSinceLaunch, secondsSinceLaunch.isFinite else { return false }
        return secondsSinceLaunch >= reopenSettleSeconds
    }

    /// Quit after a user launch only if no client has activated the input method
    /// meanwhile (D18: never exit while typing could need it).
    public static func quitsAfterOpeningHostApp(origin: LaunchOrigin, clientActivated: Bool) -> Bool
    {
        origin == .user && !clientActivated
    }
}
