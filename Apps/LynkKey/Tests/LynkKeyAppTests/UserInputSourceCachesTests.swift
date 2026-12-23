import Foundation
import Testing

@testable import LynkKey

@Suite("Input source caches")
struct UserInputSourceCachesTests {
    @Test(
        "a folder macOS keeps closed or that vanished is skipped; no permission or other errors count as failures",
        arguments: [
            (NSFileReadNoSuchFileError, true), (NSFileReadNoPermissionError, false),
            (NSFileReadUnknownError, false),
        ])
    func closedFolder(code: Int, skipped: Bool) {
        #expect(
            UserInputSourceCaches.isClosedToLynkKey(NSError(domain: NSCocoaErrorDomain, code: code))
                == skipped)
    }

    @Test("a POSIX error with the same number is not taken for a closed folder")
    func otherDomain() {
        #expect(
            !UserInputSourceCaches.isClosedToLynkKey(
                NSError(domain: NSPOSIXErrorDomain, code: NSFileReadNoSuchFileError)))
    }
}
