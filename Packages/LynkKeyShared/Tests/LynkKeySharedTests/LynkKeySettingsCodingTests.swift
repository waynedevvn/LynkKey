import Testing

@testable import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("LynkKeySettings coding")
struct LynkKeySettingsCodingTests {
    func decode(_ json: String) throws -> LynkKeySettings {
        try JSONDecoder().decode(LynkKeySettings.self, from: Data(json.utf8))
    }

    @Test("round trip keeps every field")
    func roundTrip() throws {
        var s = LynkKeySettings(
            typingMethod: .simpleTelex, tonePlacement: .classic, freeMarking: false,
            autoRestore: false, addMarksToTypedWords: false, advanced: .consonantShortcuts)
        s.upsert(
            AppRule(
                bundleID: "com.google.Chrome", displayName: "Google Chrome",
                underline: true, source: .suggested))
        s.upsert(AppRule(bundleID: "com.apple.Terminal"))
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(LynkKeySettings.self, from: data) == s)
    }

    @Test("empty object decodes to D15 defaults")
    func emptyObject() throws {
        #expect(try decode("{}") == .defaults)
    }

    @Test("unknown values and wrong types fall back to defaults, known ones are kept")
    func lenientValues() throws {
        let s = try decode(
            """
            {"typingMethod":"dvorak","tonePlacement":"classic","freeMarking":"yes",
             "advanced":"both","futureKey":42}
            """)
        #expect(s.typingMethod == .telex)
        #expect(s.tonePlacement == .classic)
        #expect(s.freeMarking)
        #expect(s.advanced == .off)
    }

    @Test("a malformed rule is dropped without losing the others")
    func lenientRules() throws {
        let s = try decode(
            """
            {"appRules":[{"bundleID":"a","underline":"yes"},{"underline":true},
                         {"bundleID":""},{"bundleID":"b","underline":true,"source":"klingon"}]}
            """)
        #expect(
            s.appRules == [
                AppRule(bundleID: "a"),
                AppRule(bundleID: "b", underline: true),
            ])
    }

    @Test("settings with legacy keys still load (D5, D18)")
    func legacyModeKeys() throws {
        // Legacy keys: a start mode per rule ("mode") and "rememberModePerApp".
        let s = try decode(
            """
            {"typingMethod":"vni","rememberModePerApp":true,
             "appRules":[{"bundleID":"com.apple.Terminal","mode":"english","underline":true,
                          "source":"suggested","displayName":"Terminal"},
                         {"bundleID":"com.apple.Safari","mode":"english"},
                         {"bundleID":"com.apple.Notes","mode":"vietnamese","underline":true}]}
            """)
        #expect(s.typingMethod == .vni)
        // Every rule survives with its underline choice; the mode is dropped.
        #expect(
            s.appRules == [
                AppRule(
                    bundleID: "com.apple.Terminal", displayName: "Terminal", underline: true,
                    source: .suggested),
                AppRule(bundleID: "com.apple.Safari"),
                AppRule(bundleID: "com.apple.Notes", underline: true),
            ])
        // Re-saving drops the old keys.
        let json = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        #expect(!json.contains("rememberModePerApp"))
        #expect(!json.contains("\"mode\""))
    }

    @Test("the typeface is kept; a wrong one falls back to the usual")
    func typeface() throws {
        let chosen = LynkKeySettings(typeface: "Avenir Next")
        let json = String(decoding: try JSONEncoder().encode(chosen), as: UTF8.self)
        #expect(try decode(json) == chosen)
        #expect(try decode(#"{"typeface":7}"#).typeface.isEmpty)
    }

    /// Their own keys are tested in `KeyShortcutTests`.
    private func shortcuts() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(Shortcuts.standard), as: UTF8.self)
    }

    @Test("encoded keys are stable (read by the input method)")
    func stableKeys() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = String(decoding: try encoder.encode(LynkKeySettings.defaults), as: UTF8.self)
        #expect(
            json == """
                {"addMarksToTypedWords":true,"advanced":"off","aiApps":[],"aiRefine":true,\
                "aiServices":[],"appRules":[],"autoRestore":true,"chatName":"","checkGrammar":true,"checkSpelling":true,\
                "freeMarking":true,"offersAnywhere":true,"ownMenuBarIcon":true,"ownWords":[],"refusedApps":[],\
                "shortcuts":\(try shortcuts()),"suggestNext":true,\
                "suggestVersions":true,\
                "tonePlacement":"modern","typeface":"",\
                "typingMethod":"telex","voice":""}
                """)
    }
}

@Suite("Refine settings (D46)")
struct RefineSettingsTests {
    private func service(_ id: String) -> AIService {
        AIService(id: id, name: id, address: "https://\(id).example", model: "m")
    }

    @Test("a new service is used at once; after the one in use comes this Mac, not another service")
    func services() {
        var settings = LynkKeySettings(aiRefine: true)
        #expect(settings.aiService == nil)
        settings.upsert(service("a"))
        settings.upsert(service("b"))
        #expect(settings.aiService?.id == "b")
        settings.upsert(service("a"))
        #expect(settings.aiService?.id == "b")
        settings.removeService("b")
        #expect(settings.aiServices.map(\.id) == ["a"])
        #expect(settings.aiService == nil)
    }

    @Test(
        "text goes over https, or to this Mac",
        arguments: [
            ("https://api.example.com/v1/", "https://api.example.com/v1"),
            (" http://localhost:8080/v1", "http://localhost:8080/v1"),
            ("http://127.0.0.1:1", "http://127.0.0.1:1"), ("http://api.example.com", nil),
            ("api.example.com", nil), ("https://me@example.com", nil), ("file:///etc", nil),
            ("", nil),
        ])
    func addresses(address: String, url: String?) {
        let service = AIService(name: "a", address: address, model: "m")
        #expect(service.url?.absoluteString == url)
    }

    @Test(
        "on without a saved value, off when saved off; the services survive, a wrong type is dropped"
    )
    func coding() throws {
        func decode(_ json: String) throws -> LynkKeySettings {
            try JSONDecoder().decode(LynkKeySettings.self, from: Data(json.utf8))
        }
        #expect(
            try decode("{}").writingHelp
                == WritingHelp(spelling: true, grammar: true, next: true, versions: true))
        #expect(try decode("{}").aiRefine)
        #expect(try !decode(#"{"aiRefine":false}"#).aiRefine)
        #expect(try decode("{}").aiService == nil)
        #expect(
            try decode(#"{"aiRefine":"yes","aiServices":[3],"typingMethod":"vni"}"#).typingMethod
                == .vni)
        var settings = LynkKeySettings.defaults
        settings.aiRefine = true
        settings.upsert(service("a"))
        settings.checkGrammar = true
        settings.aiApps = ["com.apple.Notes"]
        settings.voice = "ngắn, thân"
        settings.learn(" Lynk ")
        settings.learn("lynk")
        #expect(settings.ownWords == ["Lynk"])
        let saved = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(LynkKeySettings.self, from: saved) == settings)
    }

    @Test("a service reads by itself only in the apps turned on, the AI of this Mac elsewhere")
    func reader() {
        var settings = LynkKeySettings(
            aiServices: [service("a")], aiServiceID: "a", aiApps: ["notes"])
        #expect(settings.reader(in: "notes")?.id == "a")
        #expect(settings.reader(in: "mail") == nil)
        settings.letServiceRead(true, in: "chat")
        #expect(settings.reader(in: "chat")?.id == "a")
        settings.letServiceRead(false, in: "chat")
        #expect(settings.reader(in: "chat") == nil && settings.refusedApps == ["chat"])
        settings.removeService("a")
        #expect(settings.reader(in: "notes") == nil)
        (settings.checkSpelling, settings.checkGrammar) = (false, false)
        (settings.suggestNext, settings.suggestVersions) = (false, false)
        #expect(settings.writingHelp == nil)
    }
}
