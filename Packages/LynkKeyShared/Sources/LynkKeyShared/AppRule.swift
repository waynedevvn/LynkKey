/// What Lynk Key does in one app, identified by bundle ID: underline or not (D5, D13), whatever
/// its `source`.
public struct AppRule: Sendable, Codable, Equatable, Hashable, Identifiable {
    /// Where the rule comes from.
    public enum Source: String, Sendable, Codable, CaseIterable {
        /// From the compatibility list (D13); shown with the "Suggested" chip.
        case suggested
        /// Added by the user.
        case user
    }

    public var bundleID: String
    /// Name to show when the app cannot be found on this Mac.
    public var displayName: String?
    /// Use marked text (underlined) instead of replacing in place (D13).
    public var underline: Bool
    public var source: Source

    public var id: String { bundleID }

    public init(
        bundleID: String,
        displayName: String? = nil,
        underline: Bool = false,
        source: Source = .user
    ) {
        self.bundleID = bundleID
        self.displayName = displayName
        self.underline = underline
        self.source = source
    }

    private enum CodingKeys: String, CodingKey {
        case bundleID, displayName, underline, source
    }

    /// Lenient like `LynkKeySettings` (D18): only `bundleID` is required, and unknown keys are
    /// dropped on save.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let bundleID = try c.decode(String.self, forKey: .bundleID)
        guard !bundleID.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: .bundleID, in: c, debugDescription: "empty bundle ID")
        }
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            ((try? c.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
        }
        self.init(
            bundleID: bundleID,
            displayName: value(.displayName, nil as String?),
            underline: value(.underline, false),
            source: value(.source, .user)
        )
    }
}
