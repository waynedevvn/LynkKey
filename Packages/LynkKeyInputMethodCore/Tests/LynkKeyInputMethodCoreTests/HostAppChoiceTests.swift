import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("HostApp choice among copies")
struct HostAppChoiceTests {
    @Test("an Applications folder wins over build folders")
    func preferApplications() {
        let build = URL(
            fileURLWithPath:
                "/Users/someone/lynkkey/build/DerivedData/Build/Products/Debug/LynkKey.app")
        let installed = URL(fileURLWithPath: "/Applications/LynkKey.app")
        #expect(HostApp.preferred([build, installed]) == installed)
        #expect(HostApp.preferred([build]) == build)
        #expect(HostApp.preferred([]) == nil)
    }

    @Test("versions match only when both parts are known and equal")
    func versions() {
        typealias V = HostApp.Version
        #expect(V(short: "0.1.0", build: "1") == V(short: "0.1.0", build: "1"))
        #expect(V(short: "0.1.0", build: "1") != V(short: "0.1.0", build: "2"))
        #expect(V(short: "0.1.0", build: "1") != V(short: "0.2.0", build: "1"))
        #expect(V(short: nil, build: nil) != V(short: nil, build: nil))
    }
}
