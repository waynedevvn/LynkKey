import Foundation
import LynkKeyShared
import os

extension Logger {
    /// Faults outside install and settings: opening URLs, reading system names.
    static let app = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LynkKey", category: "app")
    /// Sparkle's update cycle (D7).
    static let update = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LynkKey", category: "update")
}

/// An error as fixed words for a Release log line (D8).
enum LoggedError {
    /// `InputMethodInstallerError` by its case, whose values are fixed words and numbers;
    /// any other error by domain and code, and those of its underlying error. Never the
    /// description: Foundation puts file paths in it.
    static func words(_ error: Error) -> String {
        if let installer = error as? InputMethodInstallerError { return "kind=\(installer)" }
        if error is CancellationError { return "kind=cancelled" }
        let ns = error as NSError
        var words = "domain=\(ns.domain) code=\(ns.code)"
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError {
            words += " underlying=\(underlying.domain):\(underlying.code)"
        }
        return words
    }

    /// True when `error` says the file or folder does not exist.
    static func isMissingFile(_ error: Error) -> Bool {
        let ns = error as NSError
        return (ns.domain == NSCocoaErrorDomain && ns.code == NSFileReadNoSuchFileError)
            || (ns.domain == NSPOSIXErrorDomain && ns.code == Int(ENOENT))
    }
}

/// Faults that can repeat within one run (every activation, every sheet), keyed by event
/// name and logged once per process (D8).
let logOnce = OnceGate<String>()
