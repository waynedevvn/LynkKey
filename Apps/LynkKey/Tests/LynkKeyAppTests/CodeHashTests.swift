import Foundation
import Testing

@testable import LynkKey

@Suite("Code hashes of every architecture (D37)")
struct CodeHashTests {
    @Test(
        "Mach-O headers: a universal file lists every slice, a thin file is one; anything else is unreadable"
    )
    func slices() {
        func bigEndian(_ words: [UInt32]) -> Data {
            Data(
                words.flatMap {
                    [
                        UInt8($0 >> 24), UInt8($0 >> 16 & 0xFF), UInt8($0 >> 8 & 0xFF),
                        UInt8($0 & 0xFF),
                    ]
                })
        }
        let arm64: UInt32 = 0x0100_000C
        let x86: UInt32 = 0x0100_0007
        // fat_header + two fat_arch (cputype, cpusubtype, offset, size, align).
        let fat = bigEndian([
            0xCAFE_BABE, 2, x86, 3, 0x4000, 0x100, 14, arm64, 0, 0x8000, 0x100, 14,
        ])
        #expect(
            MachOSlices.parse(fat) == [
                .init(cpuType: 0x0100_0007, cpuSubtype: 3),
                .init(cpuType: 0x0100_000C, cpuSubtype: 0),
            ])
        // fat_arch_64 entries are longer (64-bit offset and size, align, reserved).
        let fat64 = bigEndian([
            0xCAFE_BABF, 2, x86, 3, 0, 0x4000, 0, 0x100, 14, 0, arm64, 2, 0, 0x8000, 0, 0x100,
            14, 0,
        ])
        #expect(
            MachOSlices.parse(fat64) == [
                .init(cpuType: 0x0100_0007, cpuSubtype: 3),
                .init(cpuType: 0x0100_000C, cpuSubtype: 2),
            ])
        // mach_header_64, little-endian: magic, cputype, cpusubtype.
        let thin = Data([
            0xCF, 0xFA, 0xED, 0xFE, 0x0C, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00,
            0x00, 0x00,
        ])
        #expect(MachOSlices.parse(thin) == [.init(cpuType: 0x0100_000C, cpuSubtype: 0)])
        #expect(MachOSlices.parse(Data("#!/bin/sh\n".utf8)) == nil)
        #expect(MachOSlices.parse(Data()) == nil)
        // A header cut short, or a slice count that cannot be true.
        #expect(MachOSlices.parse(fat.prefix(30)) == nil)
        #expect(MachOSlices.parse(bigEndian([0xCAFE_BABE, 0])) == nil)
        #expect(MachOSlices.parse(bigEndian([0xCAFE_BABE, 5000])) == nil)
    }

    /// Runs `codesign` on a bundle made here (ad-hoc: no identity, no keychain).
    func sign(_ bundle: URL, identifier: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        process.arguments = ["--force", "--sign", "-", "--identifier", identifier, bundle.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
    }

    @Test(
        "real signatures: one hash per slice of a universal bundle; the copy the installer makes equals the embedded bundle; another signature differs and is replaced"
    )
    @MainActor
    func installedCopyEqualsEmbedded() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "lynkkey-hashes-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        // A stand-in for the input method: a bundle around a universal system binary,
        // signed ad hoc.
        let embedded = root.appendingPathComponent("App/LynkKeyInputMethod.app")
        let macOS = embedded.appendingPathComponent("Contents/MacOS")
        try fm.createDirectory(at: macOS, withIntermediateDirectories: true)
        try fm.copyItem(
            at: URL(fileURLWithPath: "/usr/bin/true"),
            to: macOS.appendingPathComponent("LynkKeyInputMethod"))
        let info: [String: Any] = [
            "CFBundleIdentifier": "com.example.lynkkey-test.inputmethod",
            "CFBundleExecutable": "LynkKeyInputMethod",
            "CFBundleVersion": "1", "CFBundlePackageType": "APPL",
        ]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: embedded.appendingPathComponent("Contents/Info.plist"))
        try sign(embedded, identifier: "com.example.lynkkey-test.inputmethod")

        let slices = try #require(MachOSlices.read(bundle: embedded))
        try #require(slices.count >= 2, "/usr/bin/true is universal")
        let hashes = try #require(CodeSignature.codeHashes(of: embedded))
        #expect(hashes.count == slices.count)
        #expect(Set(hashes.values).count == slices.count)  // each slice has its own hash
        #expect(hashes.values.allSatisfy { $0.count == 20 })

        // Not a bundle, and a bundle that is not signed: unreadable.
        #expect(CodeSignature.codeHashes(of: root.appendingPathComponent("missing.app")) == nil)

        var files = InputMethodBundleFiles(
            embeddedURL: embedded, directory: root.appendingPathComponent("Input Methods"))
        // ad-hoc signed: the team check is not what this test is about
        files.verifySignature = { _ in true }
        #expect(!files.installedMatchesEmbedded)  // nothing installed
        try files.installEmbedded()
        #expect(files.installedMatchesEmbedded)
        #expect(CodeSignature.codeHashes(of: files.installedURL) == hashes)

        // The installed copy gets another signature (same build number): it differs at
        // every architecture, and installing again makes it equal.
        try sign(files.installedURL, identifier: "com.example.lynkkey-test.other")
        let other = try #require(CodeSignature.codeHashes(of: files.installedURL))
        #expect(Set(other.keys) == Set(hashes.keys))
        #expect(Set(other.values).isDisjoint(with: Set(hashes.values)))
        #expect(!files.installedMatchesEmbedded)
        #expect(files.installed?.version == files.embedded?.version)
        try files.installEmbedded()
        #expect(files.installedMatchesEmbedded)
    }
}
