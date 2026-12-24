import Foundation

/// The releases listed in Sparkle's appcast, for the look the refine helper takes while the app is
/// closed (D7). It only says that there is a new version: Sparkle reads the feed again, checks its
/// signatures and installs.
public struct Appcast: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var build: Int
        /// Nil for a stable release.
        public var channel: String?
        public var minimumSystem: [Int]
    }

    public var items: [Item]

    /// Nil when `data` is not a whole appcast.
    public init?(_ data: Data) {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse(), reader.isAppcast else { return nil }
        items = reader.items
    }

    /// The newest build above `current` that runs on macOS `system`. `betas` nil: the user has no
    /// channel yet, and gets betas while nothing else is out, as in the app. `skipped` is a build the
    /// user wants no more of.
    public func newest(
        above current: Int, betas: Bool?, skipped: Int? = nil,
        system: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> Int? {
        let takesBetas = betas ?? !items.contains { $0.channel == nil }
        let own = [system.majorVersion, system.minorVersion, system.patchVersion]
        return items.filter {
            $0.build > max(current, skipped ?? 0)
                && ($0.channel == nil || (takesBetas && $0.channel == "beta"))
                && !own.lexicographicallyPrecedes($0.minimumSystem)
        }.map(\.build).max()
    }

    private final class Reader: NSObject, XMLParserDelegate {
        var items: [Item] = []
        var isAppcast = false
        private var path: [String] = []
        private var text = ""
        private var fields: [String: String] = [:]
        private var isForMac = true

        func parser(
            _ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
            qualifiedName: String?, attributes: [String: String] = [:]
        ) {
            if path.isEmpty { isAppcast = name == "rss" }
            path.append(name)
            text = ""
            if name == "item" { (fields, isForMac) = ([:], true) }
            if path.suffix(2) == ["item", "enclosure"], let system = attributes["sparkle:os"] {
                isForMac = system == "macos"
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(
            _ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
            qualifiedName: String?
        ) {
            path.removeLast()
            if path.last == "item" {
                fields[name] = text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard name == "item", isForMac, let build = fields["sparkle:version"].flatMap(Int.init)
            else { return }
            items.append(
                Item(
                    build: build, channel: fields["sparkle:channel"],
                    minimumSystem: (fields["sparkle:minimumSystemVersion"] ?? "")
                        .split(separator: ".").compactMap { Int($0) }))
        }
    }
}
