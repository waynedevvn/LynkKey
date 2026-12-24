#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The apps Lynk Key labels "Suggested" on the Apps page (D13), shipped inside the host app and
/// updated with it (D7). The input method never reads it: underlining follows only the
/// stored rules (D13).
///
/// Decoding is lenient (D18): a malformed entry is dropped and blank bundle IDs are skipped.
///
/// Keys only the website reads are ignored here: `measured`, `inPlaceCorrect`, `measuredMacOS`,
/// `localizedNames` and the `webApps` list (docs/internal/Website.md, sections 3 and 7).
public struct CompatibilityList: Sendable, Codable, Equatable {
    /// One app, possibly under several bundle IDs; rules are per bundle ID.
    public struct Entry: Sendable, Codable, Equatable {
        public var bundleIDs: [String]
        /// Name used when the app's own name is not available.
        public var name: String?
        public var suggestUnderline: Bool
        /// Maintainers' note, never shown (N5).
        public var note: String?

        public init(
            bundleIDs: [String], name: String? = nil, suggestUnderline: Bool = true,
            note: String? = nil
        ) {
            self.bundleIDs = bundleIDs
            self.name = name
            self.suggestUnderline = suggestUnderline
            self.note = note
        }

        private enum CodingKeys: String, CodingKey {
            case bundleIDs, name, suggestUnderline, note
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let ids =
                ((try? c.decodeIfPresent([Lenient<String>].self, forKey: .bundleIDs)) ?? nil) ?? []
            var seen = Set<String>()
            let bundleIDs = ids.compactMap(\.value)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && seen.insert($0).inserted }
            guard !bundleIDs.isEmpty else {
                throw DecodingError.dataCorruptedError(
                    forKey: .bundleIDs, in: c, debugDescription: "no bundle ID")
            }
            func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
                ((try? c.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
            }
            self.init(
                bundleIDs: bundleIDs,
                name: value(.name, nil as String?),
                suggestUnderline: value(.suggestUnderline, false),
                note: value(.note, nil as String?))
        }
    }

    /// Maintainers bump it with every edit of the list; not used at run time.
    public var version: Int
    public var apps: [Entry]

    public init(version: Int = 0, apps: [Entry] = []) {
        self.version = version
        self.apps = apps
    }

    public static let empty = CompatibilityList()

    private enum CodingKeys: String, CodingKey {
        case version, apps
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let apps = ((try? c.decodeIfPresent([Lenient<Entry>].self, forKey: .apps)) ?? nil) ?? []
        self.init(
            version: ((try? c.decodeIfPresent(Int.self, forKey: .version)) ?? nil) ?? 0,
            apps: apps.compactMap(\.value))
    }

    /// Decodes `data`; an unreadable file gives the empty list (D18).
    public static func decode(_ data: Data) -> CompatibilityList {
        (try? JSONDecoder().decode(CompatibilityList.self, from: data)) ?? .empty
    }

    /// The list at `url`, or the empty list if it is missing or unreadable.
    public static func load(from url: URL?) -> CompatibilityList {
        guard let url, let data = try? Data(contentsOf: url) else { return .empty }
        return decode(data)
    }

    #if !canImport(FoundationEssentials)
        /// File name of the copy bundled with the host app.
        public static let resourceName = "CompatibilityList"

        /// The copy bundled in `bundle` (the host app), or the empty list.
        public static func bundled(in bundle: Bundle = .main) -> CompatibilityList {
            load(from: bundle.url(forResource: resourceName, withExtension: "json"))
        }
    #endif

    /// Bundle IDs suggested for underlining, in list order, without duplicates.
    public var suggestedBundleIDs: [String] {
        var seen = Set<String>()
        return apps.filter(\.suggestUnderline)
            .flatMap(\.bundleIDs)
            .filter { seen.insert($0).inserted }
    }

    /// The entry suggesting `bundleID`, if any.
    public func suggestion(for bundleID: String) -> Entry? {
        apps.first { $0.suggestUnderline && $0.bundleIDs.contains(bundleID) }
    }
}

extension LynkKeySettings {
    /// The rows of "Suggested" (D13): the installed suggested apps with no stored rule of any
    /// kind, each as the rule "Turn On Underline" would store. Nothing is stored until the
    /// user accepts it.
    public func suggestions(
        from list: CompatibilityList,
        isInstalled: (String) -> Bool
    ) -> [AppRule] {
        list.suggestedBundleIDs.compactMap { id in
            guard rule(for: id) == nil, isInstalled(id) else { return nil }
            return AppRule(
                bundleID: id, displayName: list.suggestion(for: id)?.name,
                underline: true, source: .suggested)
        }
    }

    /// "Turn On Underline" on a row of `suggestions`, the only way a suggestion turns
    /// underline on (D13).
    public mutating func acceptSuggestion(_ suggestion: AppRule) {
        var rule = suggestion
        rule.underline = true
        rule.source = .suggested
        upsert(rule)
    }

    /// Sets the underline choice of the stored rule for `bundleID`, keeping the rule and its
    /// source; does nothing without a stored rule.
    public mutating func setUnderline(_ underline: Bool, for bundleID: String) {
        guard var updated = rule(for: bundleID) else { return }
        updated.underline = underline
        upsert(updated)
    }

    /// The underline choice of the stored rule for `bundleID`, `fallback` without one; a
    /// key path to it gives a binding with no closures. Setting it is `setUnderline(_:for:)`.
    public subscript(underline bundleID: String, fallback fallback: Bool) -> Bool {
        get { rule(for: bundleID)?.underline ?? fallback }
        set { setUnderline(newValue, for: bundleID) }
    }
}
