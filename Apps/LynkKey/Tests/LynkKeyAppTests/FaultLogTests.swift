import Foundation
import Testing

@testable import LynkKey

@Suite("Fault log words (D8)")
struct FaultLogTests {
    @Test func foundationErrorIsLoggedWithoutItsPath() throws {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("lynkkey-private-\(UUID().uuidString)")
        let error = try #require(throws: (any Error).self) {
            try FileManager.default.copyItem(
                at: missing, to: missing.appendingPathExtension("copy"))
        }
        let words = LoggedError.words(error)
        #expect(!words.contains(missing.lastPathComponent))
        #expect(!words.contains("/"))
        #expect(words.hasPrefix("domain=\(NSCocoaErrorDomain) code=\(NSFileReadNoSuchFileError)"))
        #expect(LoggedError.isMissingFile(error))
    }

    @Test func underlyingErrorIsNamedByDomainAndCode() {
        let underlying = NSError(domain: NSPOSIXErrorDomain, code: Int(EACCES))
        let error = NSError(
            domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError,
            userInfo: [NSUnderlyingErrorKey: underlying, NSFilePathErrorKey: "/Users/someone/x"])
        #expect(
            LoggedError.words(error)
                == "domain=\(NSCocoaErrorDomain) code=\(NSFileWriteNoPermissionError) underlying=\(NSPOSIXErrorDomain):\(EACCES)"
        )
        #expect(!LoggedError.isMissingFile(error))
    }

    @Test func installerErrorIsNamedByItsCase() {
        #expect(LoggedError.words(InputMethodInstallerError.notOwnerCopy) == "kind=notOwnerCopy")
        #expect(
            LoggedError.words(InputMethodInstallerError.failed("swap errno 5"))
                == "kind=failed(\"swap errno 5\")")
        #expect(LoggedError.words(CancellationError()) == "kind=cancelled")
    }
}
