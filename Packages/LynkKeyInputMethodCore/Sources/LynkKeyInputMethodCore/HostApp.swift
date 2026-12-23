import AppKit
import Security
import os

/// Finds the host app (Lynk Key, the Settings app) for the input menu's "Lynk Key Settings…".
///
/// LaunchServices may know many old copies on a development machine, and
/// `urlForApplication(withBundleIdentifier:)` can pick any of them. So `choose` tries the
/// candidates in a fixed order and opens a copy only if its signature passes (`accepts`),
/// since any app can claim the host's bundle ID. The order and the sandbox limits behind it
/// are in Architecture.md, "Khởi chạy bộ gõ".
public enum HostApp {
    /// Info.plist key of the input method holding the host app's bundle ID
    /// (`$(BUNDLE_ID_PREFIX)` in project.yml), so the ID is never written in code.
    static let bundleIDInfoKey = "LynkKeyHostAppBundleIdentifier"

    /// Why `url` chose the app it returned (for the log).
    enum Reason: String {
        case running
        case enclosing
        case sameVersion = "same-version"
        case applicationsFolder = "applications-folder"
        case userApplications = "user-applications"
        case onlyKnown = "only-known"
    }

    /// The host app to open and why, or nil if none fits.
    static func url(
        bundle: Bundle = .main, workspace: NSWorkspace = .shared,
        folders: [URL] = applicationFolders(),
        verify: ((URL, String) -> Trust)? = nil
    ) -> (url: URL, reason: Reason)? {
        guard let hostID = bundle.object(forInfoDictionaryKey: bundleIDInfoKey) as? String,
            !hostID.isEmpty, !hostID.contains("$(")
        else { return nil }
        let check: (URL) -> Trust = { url in
            (verify ?? HostAppSignature.trust(_:hostID:))(url, hostID)
        }
        let version = Version(bundle: bundle)
        let known = workspace.urlsForApplications(withBundleIdentifier: hostID)
        let candidates = Candidates(
            running: NSRunningApplication.runningApplications(withBundleIdentifier: hostID)
                .filter { !$0.isTerminated }.compactMap(\.bundleURL),
            enclosing: enclosingApp(of: bundle.bundleURL).flatMap {
                Bundle(url: $0)?.bundleIdentifier == hostID ? $0 : nil
            },
            sameVersion: known.filter { Version(bundle: Bundle(url: $0)) == version },
            scanned: { accept in scan(folders, hostID: hostID, version: version, accept: accept) },
            known: known,
            systemFolder: folders.first,
            userFolder: userApplicationsFolder())
        return choose(candidates, verify: check)
    }

    /// The copies `choose` tries, in this order.
    struct Candidates {
        /// Running copies of the host app.
        var running: [URL]
        /// The app this bundle is nested in, if it has the host's bundle ID.
        var enclosing: URL?
        /// Copies LaunchServices knows with the input method's version: the installed input
        /// method is a copy the host app made, so a matching host has the same version.
        var sameVersion: [URL]
        /// The first copy in the Applications folder with the host's ID and version that the
        /// closure accepts, read only when the steps before found nothing: an app copied
        /// without Finder (`ditto`, a package manager) may be unknown to LaunchServices for a while.
        var scanned: ((URL) -> Bool) -> URL?
        /// Every copy LaunchServices knows.
        var known: [URL]
        /// /Applications.
        var systemFolder: URL?
        /// ~/Applications in the user's real home folder (`userApplicationsFolder`).
        var userFolder: URL?
    }

    /// The first candidate, in the order of `Candidates`, that `verify` accepts for its
    /// reason (`accepts`).
    static func choose(_ c: Candidates, verify: (URL) -> Trust) -> (url: URL, reason: Reason)? {
        func ok(_ url: URL, _ reason: Reason) -> Bool { accepts(verify(url), reason: reason) }
        if let url = c.running.first(where: { ok($0, .running) }) { return (url, .running) }
        if let url = c.enclosing, ok(url, .enclosing) { return (url, .enclosing) }
        if let url = preferred(c.sameVersion.filter { ok($0, .sameVersion) }) {
            return (url, .sameVersion)
        }
        if let url = c.scanned({ ok($0, .applicationsFolder) }) {
            return (url, .applicationsFolder)
        }
        // D37: with no copy in /Applications that passes, the copy directly in
        // ~/Applications is the host.
        if let system = c.systemFolder, let user = c.userFolder,
            !c.known.contains(where: { isDirectly($0, in: system) && verify($0) == .trusted }),
            let url = c.known.first(where: { isDirectly($0, in: user) && ok($0, .userApplications) }
            )
        {
            return (url, .userApplications)
        }
        if c.known.count == 1, let only = c.known.first, ok(only, .onlyKnown) {
            return (only, .onlyKnown)
        }
        return nil
    }

    /// What the signature check of a candidate found (`HostAppSignature`).
    enum Trust: Equatable {
        /// Validly signed by this input method's team, with the host's bundle ID.
        case trusted
        /// Readable, and not signed that way: never opened.
        case untrusted
        /// Could not be checked: the sandbox hides the bundle (a copy in a home folder), or
        /// this input method has no Team ID of its own (ad-hoc signed).
        case unknown
    }

    /// An unchecked candidate (`Trust.unknown`) opens only as the running host app, the app
    /// this bundle came in, or the ~/Applications copy (D37), because the sandbox cannot
    /// read a home folder. `untrusted` never opens.
    static func accepts(_ trust: Trust, reason: Reason) -> Bool {
        switch trust {
        case .trusted: return true
        case .untrusted: return false
        case .unknown:
            return reason == .running || reason == .enclosing || reason == .userApplications
        }
    }

    /// Opens and activates the host app found by `url`, logging under `logger` (D8:
    /// reason only, the path private). `completion` runs on the main thread with whether
    /// the app opened (false if none fits or opening failed).
    @MainActor
    public static func open(
        logger: Logger, completion: (@MainActor @Sendable (Bool) -> Void)? = nil
    ) {
        guard let (url, reason) = url() else {
            let hostID = Bundle.main.object(forInfoDictionaryKey: bundleIDInfoKey) as? String
            let known =
                hostID.map { NSWorkspace.shared.urlsForApplications(withBundleIdentifier: $0) }
                ?? []
            let readable = known.filter { Version(bundle: Bundle(url: $0)).short != nil }.count
            logger.error(
                "event=host-app-not-found host_id=\(hostID == nil ? 0 : 1, privacy: .public) known=\(known.count, privacy: .public) readable=\(readable, privacy: .public)"
            )
            completion?(false)
            return
        }
        // The path, and the error's description, may name the home folder.
        logger.notice(
            "event=host-app-open reason=\(reason.rawValue, privacy: .public) path=\(url.path, privacy: .private)"
        )
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            if let error {
                let code = (error as NSError).code
                logger.error(
                    "event=host-app-open-failed code=\(code, privacy: .public) error=\(String(describing: error), privacy: .private)"
                )
            } else {
                logger.notice("event=host-app-opened")
            }
            let opened = error == nil
            DispatchQueue.main.async { MainActor.assumeIsolated { completion?(opened) } }
        }
    }

    /// The refine helper inside the host app; nil unless the app's signature was checked and
    /// passed, which covers the code nested in it: the helper is given what the user writes. A
    /// copy the sandbox cannot read (`Trust.unknown`) does not do.
    public static func refineHelper() -> URL? {
        let trusted = { (url: URL, hostID: String) -> Trust in
            HostAppSignature.trust(url, hostID: hostID) == .trusted ? .trusted : .untrusted
        }
        guard let app = url(verify: trusted)?.url else { return nil }
        let helper = app.appendingPathComponent("Contents/Library/Helpers/LynkKeyRefine.app")
        return (try? helper.checkResourceIsReachable()) == true ? helper : nil
    }

    /// /Applications. The user domain would resolve inside the sandbox container.
    static func applicationFolders() -> [URL] {
        FileManager.default.urls(for: .applicationDirectory, in: .localDomainMask)
    }

    /// ~/Applications in the user's real home folder, from the password database: in the
    /// sandbox, `FileManager`'s user domain and `homeDirectoryForCurrentUser` resolve inside
    /// the container.
    static func userApplicationsFolder() -> URL? {
        guard let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir,
            case let home = String(cString: dir), !home.isEmpty
        else {
            HostAppSignature.logger.error("event=home-folder-unread")
            return nil
        }
        return URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent(
            "Applications", isDirectory: true)
    }

    /// `url` is an item directly inside `folder` (not nested deeper).
    static func isDirectly(_ url: URL, in folder: URL) -> Bool {
        url.standardizedFileURL.deletingLastPathComponent().path == folder.standardizedFileURL.path
    }

    /// First `.app` directly in one of `folders`, where an install puts it, with `hostID`
    /// and `version`, that `accept` takes.
    static func scan(
        _ folders: [URL], hostID: String, version: Version,
        accept: (URL) -> Bool = { _ in true }
    ) -> URL? {
        for folder in folders {
            let items =
                (try? FileManager.default.contentsOfDirectory(
                    at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]))
                ?? []
            for url in items.sorted(by: { $0.path < $1.path }) where url.pathExtension == "app" {
                guard let app = Bundle(url: url), app.bundleIdentifier == hostID else { continue }
                if Version(bundle: app) == version, accept(url) { return url }
            }
        }
        return nil
    }

    /// `X.app` for `X.app/Contents/Library/Input Methods/<bundle>`, else nil.
    static func enclosingApp(of bundleURL: URL) -> URL? {
        let inputMethods = bundleURL.deletingLastPathComponent()
        let library = inputMethods.deletingLastPathComponent()
        let contents = library.deletingLastPathComponent()
        let app = contents.deletingLastPathComponent()
        guard inputMethods.lastPathComponent == "Input Methods",
            library.lastPathComponent == "Library",
            contents.lastPathComponent == "Contents",
            app.pathExtension == "app"
        else { return nil }
        return app
    }

    /// First copy inside an Applications folder (/Applications, ~/Applications), else the
    /// first candidate.
    static func preferred(_ candidates: [URL]) -> URL? {
        candidates.first { $0.pathComponents.dropLast().contains("Applications") }
            ?? candidates.first
    }

    /// Marketing version + build number; nil parts never match.
    struct Version: Equatable {
        var short: String?
        var build: String?

        init(short: String?, build: String?) {
            self.short = short
            self.build = build
        }

        init(bundle: Bundle?) {
            short = bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            build = bundle?.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        }

        static func == (a: Version, b: Version) -> Bool {
            guard let aShort = a.short, let aBuild = a.build else { return false }
            return aShort == b.short && aBuild == b.build
        }
    }
}

/// The signature check of a host app candidate: validly signed, chaining to Apple, with the
/// host's bundle ID and a leaf certificate of this input method's own team (D37).
///
/// A code requirement, as the host app checks the input method (`CodeSignature` in
/// Apps/LynkKey): comparing Team IDs read from two signatures would accept two ad-hoc
/// signatures, whose Team ID is whatever their maker wrote. The Security calls run inside
/// the sandbox but need the bundle's files, so a copy the sandbox hides is
/// `HostApp.Trust.unknown`.
enum HostAppSignature {
    /// Same subsystem and category as `settingsLogger`; a separate one because the test
    /// target compiles this file without SharedSettings.swift (project.yml).
    static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod",
        category: "settings")

    /// Trust of the bundle at `url` for host bundle ID `hostID`, against this process's
    /// own Team ID.
    static func trust(_ url: URL, hostID: String) -> HostApp.Trust {
        trust(url, hostID: hostID, teamID: ownTeamID)
    }

    /// Trust of the bundle at `url` for `hostID` and `teamID`; a nil `teamID` checks nothing.
    static func trust(_ url: URL, hostID: String, teamID: String?) -> HostApp.Trust {
        guard isReadable(url) else { return .unknown }
        guard let teamID, let requirement = requirementText(identifier: hostID, teamID: teamID)
        else { return .unknown }
        return isValid(url, requirement: requirement) ? .trusted : .untrusted
    }

    /// The sandbox lets this process read the bundle's Info.plist.
    static func isReadable(_ url: URL) -> Bool {
        (try? Data(contentsOf: url.appendingPathComponent("Contents/Info.plist"))) != nil
    }

    /// The requirement a host app candidate must meet; nil when a value cannot be quoted
    /// safely (only letters, digits, `.`, `-`, `_`).
    static func requirementText(identifier: String, teamID: String) -> String? {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_")
        guard !identifier.isEmpty, !teamID.isEmpty,
            identifier.allSatisfy(allowed.contains), teamID.allSatisfy(allowed.contains)
        else { return nil }
        return
            "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(teamID)\""
    }

    /// `url` is validly signed (all architectures, nested code, strict) and meets the
    /// requirement `text`. Any failure (not code, not signed, another signer) is false.
    static func isValid(_ url: URL, requirement text: String) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess,
            let requirement,
            SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code
        else {
            logger.error("event=host-app-signature-unreadable")
            return false
        }
        let flags = SecCSFlags(
            rawValue: SecCSFlags.RawValue(
                kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate))
        let status = SecStaticCodeCheckValidity(code, flags, requirement)
        if status != errSecSuccess {
            // The status only: the path may name the home folder.
            logger.error("event=host-app-signature-invalid status=\(status, privacy: .public)")
        }
        return status == errSecSuccess
    }

    /// This process's Team ID, read once from its own signature; nil when ad-hoc signed or
    /// when the signature cannot be read, which is logged: no host app copy outside the
    /// three of `HostApp.accepts` opens then.
    static let ownTeamID: String? = {
        var me: SecCode?
        var staticMe: SecStaticCode?
        var info: CFDictionary?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me,
            SecCodeCopyStaticCode(me, [], &staticMe) == errSecSuccess, let staticMe,
            SecCodeCopySigningInformation(
                staticMe, SecCSFlags(rawValue: SecCSFlags.RawValue(kSecCSSigningInformation)),
                &info) == errSecSuccess
        else {
            logger.error("event=own-signature-unreadable")
            return nil
        }
        guard let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String,
            !team.isEmpty
        else { return nil }
        return team
    }()
}
