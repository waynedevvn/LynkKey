import Foundation
import os

/// A name of macOS's own interface that Lynk Key's text mentions (D38).
enum SystemUIName: String, CaseIterable, Sendable {
    case systemSettings, general, loginItemsAndExtensions, keyboard, inputSources
    case edit, add, done, allow, dontAllow, logOut, applications, trash, vietnamese
    /// The "Allow … to enable …?" dialog macOS shows; the title takes the input method's name
    /// twice.
    case allowDialogTitle, allowDialogBody
    /// Lynk Key's own input source as macOS lists it, in the system's languages like every name
    /// here (D41).
    case lynkKeyInputSource

    /// The name in English: what the macOS strings are keyed by, and the fallback.
    var english: String {
        switch self {
        case .systemSettings: "System Settings"
        case .general: "General"
        case .loginItemsAndExtensions: "Login Items & Extensions"
        case .keyboard: "Keyboard"
        case .inputSources: "Input Sources"
        case .edit: "Edit…"
        case .add: "Add"
        case .done: "Done"
        case .allow: "Allow"
        case .dontAllow: "Don’t Allow"
        case .logOut: "Log Out"
        case .applications: "Applications"
        case .trash: "Trash"
        case .vietnamese: "Vietnamese"
        case .allowDialogTitle: "Allow “%1$@” to enable “%2$@”?"
        case .allowDialogBody:
            "The developer of the input source will be able to access anything you type with this input source. This could include sensitive information such as your credit card number or home address."
        // The "en" value of the mode name in Apps/LynkKeyInputMethod/Resources/InfoPlist.xcstrings.
        case .lynkKeyInputSource: "Lynk – Vietnamese"
        }
    }
}

/// Where a name is in the system's own strings (read only).
enum SystemUITable: String, CaseIterable, Sendable {
    case systemSettings, systemSettingsInfo, keyboardSettings, generalSettings, loginWindow,
        folderNames, finderNames
    /// The input method's `InfoPlist.strings`, per language (key: the input mode ID).
    case lynkKeyInputMethod
}

/// Names of macOS's interface as the user's macOS shows them (D38), read from the system's
/// own tables in the system's preferred languages, which can differ from this process's
/// (D41), as `LayoutNames` does. A name found in no preferred language is shown in English.
///
/// The tables are `language → key → value` (the shape of a `.loctable`), searched by the key
/// whose English value is `SystemUIName.english`, or by a fixed key.
struct SystemUINames: Sendable {
    typealias Table = [String: [String: String]]

    let languages: [String]
    let tables: [SystemUITable: Table]
    /// The name of a language in another one, for the Input Sources group; nil when unknown.
    let languageName: @Sendable (_ code: String, _ in: String) -> String?

    /// Table and lookup rule of each name. `nil` key: match the English text.
    static func location(of name: SystemUIName) -> (table: SystemUITable, fixedKey: String?)? {
        switch name {
        case .systemSettings: (.systemSettingsInfo, "CFBundleDisplayName")
        case .general, .keyboard: (.systemSettings, nil)
        case .loginItemsAndExtensions: (.generalSettings, nil)
        case .inputSources, .edit, .add, .done, .allow, .dontAllow, .allowDialogTitle,
            .allowDialogBody:
            (.keyboardSettings, nil)
        case .logOut: (.loginWindow, nil)
        case .applications: (.folderNames, nil)
        case .trash: (.finderNames, nil)
        // By the input mode ID (D24, D37): an older installed input method may name itself
        // differently, and macOS shows that name.
        case .lynkKeyInputSource:
            (.lynkKeyInputMethod, "com.waynedevvn.lynkkey.inputmethod.LynkKey.vi")
        case .vietnamese: nil
        }
    }

    func name(_ name: SystemUIName) -> String {
        if name == .vietnamese {
            for language in languages {
                if let primary = Self.candidates(language).last,
                    let value = languageName("vi", primary), !value.isEmpty
                {
                    return value
                }
            }
            return name.english
        }
        guard let (tableID, fixedKey) = Self.location(of: name), let table = tables[tableID] else {
            return name.english
        }
        let key = fixedKey ?? Self.key(forEnglish: name.english, in: table)
        guard let key else { return name.english }
        for language in languages {
            for candidate in Self.candidates(language) {
                if let value = table[candidate]?[key], !value.isEmpty { return value }
            }
            // Some tables have no English column: an English language means the English name.
            if Self.candidates(language).last == "en" { return name.english }
        }
        return name.english
    }

    /// "System Settings › Keyboard › Input Sources" as the user's macOS names them.
    func path(_ names: SystemUIName...) -> String {
        names.map { name($0) }.joined(separator: " › ")
    }

    // Names used in sentences, by purpose.
    var systemSettings: String { name(.systemSettings) }
    var inputSources: String { name(.inputSources) }
    var applications: String { name(.applications) }
    var trash: String { name(.trash) }
    var allow: String { name(.allow) }
    var dontAllow: String { name(.dontAllow) }
    var edit: String { name(.edit) }
    var add: String { name(.add) }
    var done: String { name(.done) }
    var logOut: String { name(.logOut) }
    var vietnamese: String { name(.vietnamese) }
    var lynkKeyInputSource: String { name(.lynkKeyInputSource) }
    func allowDialogTitle(app: String) -> String {
        String(format: name(.allowDialogTitle), app, app)
    }
    var allowDialogBody: String { name(.allowDialogBody) }
    var keyboardPath: String { path(.systemSettings, .keyboard) }
    var inputSourcesPath: String { path(.systemSettings, .keyboard, .inputSources) }
    var loginItemsPath: String { path(.systemSettings, .general, .loginItemsAndExtensions) }

    /// `LayoutNames.candidates`.
    static func candidates(_ language: String) -> [String] { LayoutNames.candidates(for: language) }

    /// The key whose English value is `english`; tables without an English column
    /// (English is the key) are matched by the key itself.
    static func key(forEnglish english: String, in table: Table) -> String? {
        if let en = table["en"] {
            return en.first { $0.value == english }?.key
        }
        return table.values.contains { $0[english] != nil } ? english : nil
    }

    // MARK: The real system

    private static let extensions = "/System/Library/ExtensionKit/Extensions/"

    static func tableURLs() -> [SystemUITable: URL] {
        [
            .systemSettings: URL(
                fileURLWithPath:
                    "/System/Applications/System Settings.app/Contents/Resources/Localizable.loctable"
            ),
            .systemSettingsInfo: URL(
                fileURLWithPath:
                    "/System/Applications/System Settings.app/Contents/Resources/InfoPlist.loctable"
            ),
            .keyboardSettings: URL(
                fileURLWithPath: extensions
                    + "KeyboardSettings.appex/Contents/Resources/Localizable.loctable"),
            .generalSettings: URL(
                fileURLWithPath: extensions
                    + "GeneralSettings.appex/Contents/Resources/Localizable.loctable"),
            .loginWindow: URL(
                fileURLWithPath:
                    "/System/Library/CoreServices/loginwindow.app/Contents/Resources/loginwindow.loctable"
            ),
        ]
    }

    static let folderNamesDirectory = URL(
        fileURLWithPath: "/System/Library/CoreServices/SystemFolderLocalizations")

    /// Finder's own strings, where "Trash" is keyed by its English name.
    static let finderResources = URL(
        fileURLWithPath: "/System/Library/CoreServices/Finder.app/Contents/Resources")

    /// Reads every table; one that cannot be read is left out (its names come out in English).
    static func loadTables() -> [SystemUITable: Table] {
        var result: [SystemUITable: Table] = [:]
        for (id, url) in tableURLs() {
            result[id] = LayoutNames.loadTable(from: url)
        }
        // macOS 26 has the name under another key.
        result[.systemSettingsInfo] = result[.systemSettingsInfo]?.mapValues { names in
            names.merging(["CFBundleDisplayName": names["CFBundleName"]].compactMapValues { $0 }) {
                own, _ in own
            }
        }
        // SystemFolderLocalizations: one `.strings` per language, keyed by the English name.
        var folders: Table = [:]
        let fm = FileManager.default
        for entry in (try? fm.contentsOfDirectory(atPath: folderNamesDirectory.path)) ?? []
        where entry.hasSuffix(".lproj") {
            let language = String(entry.dropLast(".lproj".count))
            let file = folderNamesDirectory.appendingPathComponent(entry).appendingPathComponent(
                "SystemFolderLocalizations.strings")
            if let data = try? Data(contentsOf: file),
                let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
                    as? [String: String]
            {
                folders[language] = plist
            }
        }
        result[.folderNames] = folders
        // Finder: only the "Trash" entry of each language is kept.
        var finder: Table = [:]
        for entry in (try? fm.contentsOfDirectory(atPath: finderResources.path)) ?? []
        where entry.hasSuffix(".lproj") {
            let language = String(entry.dropLast(".lproj".count))
            let file = finderResources.appendingPathComponent(entry).appendingPathComponent(
                "Localizable.strings")
            if let data = try? Data(contentsOf: file),
                let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
                    as? [String: String],
                let trash = plist["Trash"]
            {
                finder[language] = ["Trash": trash]
            }
        }
        result[.finderNames] = finder
        // macOS lists the installed copy; before install, the embedded one has the same names.
        let embedded = InputMethodBundleFiles.standardEmbeddedURL
        let installed = InputMethodBundleFiles.standardDirectory.appendingPathComponent(
            embedded.lastPathComponent)
        let inputMethod = (try? installed.checkResourceIsReachable()) == true ? installed : embedded
        result[.lynkKeyInputMethod] = stringsTables(
            in: inputMethod.appendingPathComponent("Contents/Resources"), file: "InfoPlist.strings")
        // Names then come out in English.
        for id in SystemUITable.allCases where result[id]?.isEmpty ?? true {
            Logger.app.error("event=system-names-unreadable table=\(id.rawValue, privacy: .public)")
        }
        return result
    }

    /// `<language>.lproj/<file>` of a bundle's resources, as `language → key → value`.
    static func stringsTables(in resources: URL, file: String) -> Table {
        var table: Table = [:]
        for entry in (try? FileManager.default.contentsOfDirectory(atPath: resources.path)) ?? []
        where entry.hasSuffix(".lproj") {
            let url = resources.appendingPathComponent(entry).appendingPathComponent(file)
            if let data = try? Data(contentsOf: url),
                let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
                    as? [String: String]
            {
                table[String(entry.dropLast(".lproj".count))] = plist
            }
        }
        return table
    }

    private static let loadedTables = loadTables()

    /// On the real system; `languages` defaults to the system's own list.
    static func system(languages: [String] = LayoutNames.systemLanguages()) -> SystemUINames {
        SystemUINames(languages: languages, tables: loadedTables) { code, language in
            Locale(identifier: language).localizedString(forLanguageCode: code)
        }
    }
}
