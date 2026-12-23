import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("HostApp (input menu › Lynk Key Settings…)")
struct HostAppTests {
    @Test("the app an input method bundle is nested in")
    func enclosingApp() {
        let nested = URL(
            fileURLWithPath:
                "/Applications/LynkKey.app/Contents/Library/Input Methods/LynkKeyInputMethod.app")
        #expect(HostApp.enclosingApp(of: nested)?.path == "/Applications/LynkKey.app")
    }

    @Test("an installed copy is not nested in any app")
    func installedCopy() {
        let installed = URL(
            fileURLWithPath: "/Users/someone/Library/Input Methods/LynkKeyInputMethod.app")
        #expect(HostApp.enclosingApp(of: installed) == nil)
        #expect(HostApp.enclosingApp(of: URL(fileURLWithPath: "/LynkKeyInputMethod.app")) == nil)
    }
}
