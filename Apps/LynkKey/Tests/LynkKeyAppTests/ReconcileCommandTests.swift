import Foundation
import Testing

@testable import LynkKey

@MainActor
@Suite("LynkKey --reconcile-input-method")
struct ReconcileCommandTests {
    @Test("the flag is read from the arguments, not from the program's own path")
    func arguments() {
        #expect(
            ReconcileCommand.isRequested([
                "/Applications/LynkKey.app/Contents/MacOS/LynkKey", "--reconcile-input-method",
            ]))
        #expect(
            ReconcileCommand.isRequested([
                "LynkKey", "-AppleLanguages", "(en)", "--reconcile-input-method",
            ]))
        #expect(!ReconcileCommand.isRequested(["LynkKey"]))
        #expect(!ReconcileCommand.isRequested(["--reconcile-input-method"]))
        #expect(!ReconcileCommand.isRequested(["LynkKey", "--reconcile"]))
        #expect(!ReconcileCommand.isRequested([]))
    }

    @Test("every outcome has its own exit status and one line that starts with its word")
    func reports() {
        struct Disk: Error {}
        let cases: [(Result<ReconcileOutcome, Error>, ReconcileCommand.Status, Int32)] = [
            (.success(.alreadyCurrent), .alreadyCurrent, 0),
            (.failure(InputMethodInstallerError.invalidSignature), .failed, 1),
            (.failure(Disk()), .failed, 1),
            (.success(.replaced), .replaced, 3),
            (.success(.notInstalled), .notInstalled, 4),
            (.success(.notOwnerCopy), .notOwnerCopy, 5),
            (.success(.badSignature), .badSignature, 6),
            (.success(.skipped("bundle ID com.example.other\nsecond line")), .skipped, 7),
        ]
        for (result, status, code) in cases {
            let report = ReconcileCommand.report(result)
            #expect(report.status == status)
            #expect(report.status.rawValue == code)
            #expect(report.line.hasPrefix("reconcile-input-method: \(status.word): "))
            #expect(!report.line.contains("\n"))
        }
        let statuses = ReconcileCommand.Status.allCases
        #expect(Set(statuses.map(\.rawValue)).count == statuses.count)
        #expect(Set(statuses.map(\.word)).count == statuses.count)
        // 2 stays free for a command line that cannot be read.
        #expect(!statuses.map(\.rawValue).contains(2))
    }

    @Test("the command runs the installer's reconcile, once, and reports what it did")
    func run() async {
        let notOwner = FakeInputMethodInstaller(.enabled)
        notOwner.ownerCopy = false
        #expect(await ReconcileCommand.run(notOwner).status == .notOwnerCopy)
        #expect(notOwner.calls == ["reconcile"])

        let replaced = FakeInputMethodInstaller(.enabled)
        replaced.reconcileOutcome = .replaced
        #expect(await ReconcileCommand.run(replaced).status == .replaced)
        #expect(
            await ReconcileCommand.run(FakeInputMethodInstaller(.selected)).status
                == .alreadyCurrent)
        #expect(
            await ReconcileCommand.run(FakeInputMethodInstaller(.notInstalled)).status
                == .notInstalled)
        let bad = FakeInputMethodInstaller(.enabled)
        bad.genuine = false
        #expect(await ReconcileCommand.run(bad).status == .badSignature)
        #expect(
            await ReconcileCommand.run(FakeInputMethodInstaller(.enabled, failure: .unavailable))
                .status == .failed)
    }

    @Test("on the real installer's rule: the same outcomes through SystemInputMethodInstaller")
    func runOnRig() async {
        let rig = Rig(
            installed: InputMethodBundleInfo(
                bundleID: "com.waynedevvn.lynkkey.inputmethod.LynkKey", version: "1",
                shortVersion: nil, modeIDs: []))
        #expect(await ReconcileCommand.run(rig.installer).status == .replaced)
        #expect(await ReconcileCommand.run(rig.installer).status == .alreadyCurrent)
        rig.files.genuine = false
        #expect(await ReconcileCommand.run(rig.installer).status == .badSignature)
        rig.owner.runningCopyIsOwner = false
        #expect(await ReconcileCommand.run(rig.installer).status == .notOwnerCopy)
        #expect(rig.files.log == ["copy"])
    }
}
