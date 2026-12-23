import Foundation
import notify

/// How the host app asks the running input method to quit after replacing or trashing its
/// bundle (D16, D37): a Darwin notification named after the bundle ID, so an old input method
/// hears a new host app. Any process can post one anonymously, so the input method quits only
/// when `shouldQuit` (docs/internal/research/InputMethodInstall.md section 6).
public enum InputMethodLifecycle {
    /// Which file a path points to: inode and modification time, so a bundle swapped in by
    /// `renamex_np` or moved away no longer matches.
    public struct BundleFile: Equatable, Sendable {
        let inode: UInt64
        let modified: Int64

        /// nil when nothing is at `path`.
        public static func at(_ path: String) -> BundleFile? {
            var info = stat()
            guard stat(path, &info) == 0 else { return nil }
            return BundleFile(
                inode: UInt64(info.st_ino),
                modified: Int64(info.st_mtimespec.tv_sec) * 1_000_000_000
                    + Int64(info.st_mtimespec.tv_nsec))
        }
    }

    /// Whether the executable at launch is no longer the one on disk; true when unknown at
    /// launch.
    public static func shouldQuit(launchedFrom launch: BundleFile?, now current: BundleFile?)
        -> Bool
    {
        guard let launch else { return true }
        return current != launch
    }

    public static func quitNotificationName(inputMethodBundleID: String) -> String {
        inputMethodBundleID + ".quitRequested"
    }

    /// Asks the input method with this bundle ID to quit.
    public static func requestQuit(inputMethodBundleID: String) {
        notify_post(quitNotificationName(inputMethodBundleID: inputMethodBundleID))
    }

    /// Calls `handler` on `queue` whenever a quit is requested. Keep the returned object
    /// alive; `nil` if the system refuses the registration.
    public static func observeQuitRequests(
        inputMethodBundleID: String,
        on queue: DispatchQueue,
        handler: @escaping @Sendable () -> Void
    ) -> SettingsChangeObserver? {
        SettingsChangeObserver(
            name: quitNotificationName(inputMethodBundleID: inputMethodBundleID),
            queue: queue, handler: handler)
    }
}
