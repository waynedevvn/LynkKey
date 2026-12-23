import Foundation
import Security
import Testing

@testable import LynkKey

// The code requirement of `CodeSignature` (D37), on temp copies of /usr/bin/true signed ad
// hoc here.

/// A temp copy of /usr/bin/true signed ad hoc with `identifier`.
private func adHocBinary(identifier: String) throws -> (url: URL, folder: URL) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
        "lynkkey-sig-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent("tool")
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: url)
    let codesign = Process()
    codesign.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
    codesign.arguments = ["--force", "--sign", "-", "--identifier", identifier, url.path]
    codesign.standardError = FileHandle.nullDevice
    try codesign.run()
    codesign.waitUntilExit()
    #expect(codesign.terminationStatus == 0)
    return (url, folder)
}

@Suite("Code signature requirement (D37)")
struct CodeSignatureTests {
    @Test func requirementNamesIdentifierTeamAndApple() {
        let text = CodeSignature.requirementText(
            identifier: "com.waynedevvn.lynkkey.inputmethod.LynkKey", teamID: "5R3BP67QL8")
        #expect(
            text
                == "anchor apple generic and identifier \"com.waynedevvn.lynkkey.inputmethod.LynkKey\" and certificate leaf[subject.OU] = \"5R3BP67QL8\""
        )
    }

    @Test(arguments: [
        ("", "TEAM"), ("com.x", ""), ("com.x\" or true", "TEAM"), ("com.x", "TE AM"),
        ("com.x", "T\""),
    ])
    func requirementRefusesValuesItCannotQuote(identifier: String, team: String) {
        #expect(CodeSignature.requirementText(identifier: identifier, teamID: team) == nil)
    }

    @Test func noRequirementIsNeverValid() throws {
        let tool = try adHocBinary(identifier: "com.waynedevvn.lynkkey.inputmethod.LynkKey")
        defer { try? FileManager.default.removeItem(at: tool.folder) }
        #expect(!CodeSignature.isValid(tool.url, requirement: nil))
    }

    /// The case a Team ID comparison would let through: an ad-hoc signature with the right
    /// identifier has no Team ID, like an ad-hoc host app.
    @Test func adHocSignatureFailsTheRequirement() throws {
        let identifier = "com.waynedevvn.lynkkey.inputmethod.LynkKey"
        let tool = try adHocBinary(identifier: identifier)
        defer { try? FileManager.default.removeItem(at: tool.folder) }
        let requirement = CodeSignature.requirementText(
            identifier: identifier, teamID: "5R3BP67QL8")
        #expect(!CodeSignature.isValid(tool.url, requirement: requirement))
    }

    /// Control: the same binary meets a requirement it does satisfy, so the failure above
    /// is the requirement, not an unreadable signature.
    @Test func adHocSignatureMeetsItsOwnIdentifier() throws {
        let tool = try adHocBinary(identifier: "test.lynkkey.adhoc")
        defer { try? FileManager.default.removeItem(at: tool.folder) }
        #expect(CodeSignature.isValid(tool.url, requirement: "identifier \"test.lynkkey.adhoc\""))
        #expect(!CodeSignature.isValid(tool.url, requirement: "identifier \"other\""))
    }

    @Test func unsignedFileIsNotValid() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            "lynkkey-sig-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("plain")
        try Data("not code".utf8).write(to: url)
        #expect(!CodeSignature.isValid(url, requirement: "identifier \"x\""))
    }
}
