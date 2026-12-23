import Foundation
import Testing

@testable import LynkKey

@MainActor
final class FakeFiles: InputMethodFiles {
    var embedded: InputMethodBundleInfo? = InputMethodBundleInfo(
        bundleID: imID, version: "2", shortVersion: "0.2.0", modeIDs: [modeID])
    var installed: InputMethodBundleInfo?
    var installedURL = URL(
        fileURLWithPath: "/tmp/does-not-matter/Input Methods/LynkKeyInputMethod.app")
    var isInstalled: Bool { installed != nil }
    var genuine = true
    var installedIsGenuine: Bool { !isInstalled || genuine }
    /// The installed copy's code equals the embedded one's at every architecture.
    var matches = false
    var installedMatchesEmbedded: Bool { isInstalled && matches }
    var installError: InputMethodInstallerError?
    var trashError: InputMethodInstallerError?
    /// Another process removes the installed bundle while the swap-only copy is staged.
    var goneDuringReplace = false
    var log: [String] = []

    func installEmbedded() throws {
        log.append("copy")
        if let installError { throw installError }
        installed = embedded
        genuine = true
        matches = true
    }

    func replaceInstalledWithEmbedded() throws -> Bool {
        log.append("copy")
        if let installError { throw installError }
        if goneDuringReplace { installed = nil }
        guard installed != nil else { return false }
        installed = embedded
        genuine = true
        matches = true
        return true
    }

    func moveInstalledToTrash() throws {
        log.append("trash")
        if let trashError { throw trashError }
        installed = nil
    }
}
