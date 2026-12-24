import AppKit
import SwiftUI
import Testing

@testable import LynkKeyShared

/// With families that are part of every macOS.
struct TypefaceTests {
    @Test("nothing chosen, or a font that is gone: the system's font")
    func system() {
        for name in ["", "No Such Family"] {
            let typeface = Typeface(named: name)
            #expect(typeface == .system)
            #expect(typeface.font(size: 13) == .system(size: 13, weight: nil))
            #expect(typeface.font(size: 13, weight: .medium) == .system(size: 13, weight: .medium))
            #expect(typeface.nsFont(size: 12) == NSFont.systemFont(ofSize: 12))
        }
    }

    @Test("a chosen family is used in the size and weight asked for")
    func chosen() {
        let typeface = Typeface(named: "Georgia")
        #expect(typeface.family == "Georgia")
        let (plain, bold) = (typeface.nsFont(size: 13), typeface.nsFont(size: 17, weight: .bold))
        #expect(plain.familyName == "Georgia")
        #expect(plain.pointSize == 13)
        #expect(!plain.fontDescriptor.symbolicTraits.contains(.bold))
        #expect(bold.familyName == "Georgia")
        #expect(bold.pointSize == 17)
        #expect(bold.fontDescriptor.symbolicTraits.contains(.bold))
    }

    @Test("only families with the Vietnamese letters are offered")
    func offered() {
        let offered = Typeface.offered()
        #expect(offered.contains("Arial"))
        #expect(!offered.contains("Zapf Dingbats"))
        #expect(!offered.contains(where: { $0.hasPrefix(".") }))
    }
}
