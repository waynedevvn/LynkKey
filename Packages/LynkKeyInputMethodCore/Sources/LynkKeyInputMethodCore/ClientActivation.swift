/// Whether a controller has run its activation work, and which app its client belongs to.
///
/// Right after the input method is reinstalled, an app whose text field already had focus
/// sends keys to the new controller without ever calling `activateServer`
/// (IMKCapabilities.md section 4.5), so the first key of a never-activated controller runs
/// the activation work itself, with that key's client.
public struct ClientActivation {
    /// Where `app` came from at the last activation.
    public enum AppSource: Equatable, Sendable {
        /// The client's `bundleIdentifier()`.
        case client
        /// The frontmost app, because the client gave no bundle ID (seen in Chrome).
        case frontmost
        /// Neither is known; `app` is "?" (D18).
        case unknown
    }

    /// Bundle ID of the client app for perf logs and the per-app rule (D5); "?" until an
    /// activation reads it, once per activation and never per key (N3).
    public private(set) var app = "?"
    public private(set) var appSource = AppSource.unknown
    public private(set) var hasActivated = false

    public init() {}

    /// The caller runs the activation work with this key's client, then handles the key.
    public var keyNeedsActivation: Bool { !hasActivated }

    /// Records an activation and reads the client app. `frontmost` is asked only when the
    /// client gives no bundle ID (an empty one counts as none).
    public mutating func activate(clientBundleID: () -> String?, frontmost: () -> String?) {
        hasActivated = true
        if let id = clientBundleID(), !id.isEmpty {
            app = id
            appSource = .client
        } else if let id = frontmost(), !id.isEmpty {
            app = id
            appSource = .frontmost
        } else {
            app = "?"
            appSource = .unknown
        }
    }
}
