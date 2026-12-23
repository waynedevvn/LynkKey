// Removes from a WebStorm settings folder what the typing self test left there, and nothing else:
// the temporary projects in options/trusted-paths.xml and options/recentProjects.xml, the files in
// options/externally-opened-files.xml and the workspace/<id>.xml files of those projects.
//
// Usage: webstorm-settings prune --settings DIR --tmp DIR --ledger FILE --backup DIR [--dry-run]
//   --settings  the IDE's settings folder (~/Library/Application Support/JetBrains/<name>)
//   --tmp       the temporary folder the self test ran in ($TMPDIR)
//   --ledger    the paths the self test recorded before opening them ("project<TAB>path" and
//               "file<TAB>path" lines); rewritten with the entries whose path still exists
//   --backup    where every file is copied before it is changed or moved
//
// A path belongs to the self test when the ledger lists it or when it has the self test's own
// name in --tmp: <tmp>/lynkkey-selftest-webstorm*.txt (the temporary project) or
// <tmp>/tmp.*/lynkkey-selftest-webstorm*.txt (the file it opened). It is removed only when it no
// longer exists, so a run in progress keeps its entries. A workspace file goes only when every
// project root it names is such a file. An element is removed as whole lines, checked to hold
// that element alone, and the file must parse again before it is written; otherwise the file is
// left as it was. The IDE writes these files from memory when it quits: run this only while it
// is not running.
//
// Output: one "removed<TAB>file<TAB>item" or "skipped<TAB>file<TAB>reason" line per change, then
// "summary<TAB>removed N<TAB>skipped M". Exit status: 0 done; 1 a file was skipped; 2 a bad call.

import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("webstorm-settings: \(message)\n".utf8))
    exit(2)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.first == "prune" else {
    fail(
        "usage: webstorm-settings prune --settings DIR --tmp DIR --ledger FILE --backup DIR [--dry-run]"
    )
}
arguments.removeFirst()
var settingsPath = ""
var tmpPath = ""
var ledgerPath = ""
var backupPath = ""
var dryRun = false
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    if flag == "--dry-run" {
        dryRun = true
        continue
    }
    guard let value = arguments.first else { fail("\(flag) needs a value") }
    arguments.removeFirst()
    switch flag {
    case "--settings": settingsPath = value
    case "--tmp": tmpPath = value
    case "--ledger": ledgerPath = value
    case "--backup": backupPath = value
    default: fail("unknown option \(flag)")
    }
}
guard !settingsPath.isEmpty, !tmpPath.isEmpty, !ledgerPath.isEmpty, !backupPath.isEmpty else {
    fail("--settings, --tmp, --ledger and --backup are all needed")
}

let files = FileManager.default

/// The spellings macOS gives one path under /var or /tmp: the IDE writes either.
func spellings(_ path: String) -> Set<String> {
    var trimmed = path
    while trimmed.count > 1 && trimmed.hasSuffix("/") { trimmed.removeLast() }
    var result: Set<String> = [trimmed]
    if trimmed.hasPrefix("/private/") {
        result.insert(String(trimmed.dropFirst("/private".count)))
    } else if trimmed.hasPrefix("/var/") || trimmed.hasPrefix("/tmp/") {
        result.insert("/private" + trimmed)
    }
    return result
}

enum Kind: String { case project, file }

struct LedgerEntry: Hashable {
    let kind: Kind
    let path: String
}

let ledger: [LedgerEntry] = ((try? String(contentsOfFile: ledgerPath, encoding: .utf8)) ?? "")
    .split(separator: "\n").compactMap { line in
        let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
        guard parts.count == 2, let kind = Kind(rawValue: parts[0]), parts[1].hasPrefix("/") else {
            return nil
        }
        return LedgerEntry(kind: kind, path: parts[1])
    }

let tmpSpellings = spellings(tmpPath)
let selfTestName = #/lynkkey-selftest-webstorm[a-z]*\.txt/#
let runFolderName = #/tmp\.[A-Za-z0-9]+/#

func ledgerLists(_ path: String, as kind: Kind) -> Bool {
    let wanted = spellings(path)
    return ledger.contains { $0.kind == kind && !spellings($0.path).isDisjoint(with: wanted) }
}

func hasSelfTestName(_ path: String, as kind: Kind) -> Bool {
    for tmp in tmpSpellings where path.hasPrefix(tmp + "/") {
        let parts = path.dropFirst(tmp.count + 1).split(
            separator: "/", omittingEmptySubsequences: false)
        switch kind {
        case .project:
            if parts.count == 1, parts[0].wholeMatch(of: selfTestName) != nil { return true }
        case .file:
            if parts.count == 2, parts[0].wholeMatch(of: runFolderName) != nil,
                parts[1].wholeMatch(of: selfTestName) != nil
            {
                return true
            }
        }
    }
    return false
}

/// The self test's own path, gone from the disk.
func isExpiredSelfTestPath(_ path: String, as kind: Kind) -> Bool {
    (ledgerLists(path, as: kind) || hasSelfTestName(path, as: kind))
        && !files.fileExists(atPath: path)
}

/// Finds the elements to remove and the line each starts and ends on.
final class ElementFinder: NSObject, XMLParserDelegate {
    struct Found {
        let name: String
        let label: String
        let startLine: Int
        var endLine: Int
    }
    private struct Open {
        let name: String
        let attributes: [String: String]
        let line: Int
        let label: String?
    }
    private let wants:
        (_ name: String, _ attributes: [String: String], _ ancestors: [String: String]) -> String?
    private var stack: [Open] = []
    private(set) var found: [Found] = []
    private(set) var rootURLs: [String] = []

    init(
        wants:
            @escaping (
                _ name: String, _ attributes: [String: String], _ ancestors: [String: String]
            ) -> String?
    ) {
        self.wants = wants
    }

    private var componentName: [String: String] {
        guard let component = stack.last(where: { $0.name == "component" }) else { return [:] }
        return ["component": component.attributes["name"] ?? ""]
    }

    func parser(
        _ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
        qualifiedName: String?, attributes: [String: String] = [:]
    ) {
        if name == "project-root", componentName["component"] == "ProjectRoots",
            let url = attributes["url"]
        {
            rootURLs.append(url)
        }
        let insideFound = stack.contains { $0.label != nil }
        let label = insideFound ? nil : wants(name, attributes, componentName)
        stack.append(
            Open(name: name, attributes: attributes, line: parser.lineNumber, label: label))
    }

    func parser(
        _ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
        qualifiedName: String?
    ) {
        guard let open = stack.popLast(), let label = open.label else { return }
        found.append(
            Found(name: name, label: label, startLine: open.line, endLine: parser.lineNumber))
    }
}

func parses(_ data: Data) -> Bool { XMLParser(data: data).parse() }

var removed = 0
var skipped = 0
func report(_ status: String, _ file: String, _ item: String) {
    print("\(status)\t\(file)\t\(item)")
    if status == "removed" { removed += 1 } else { skipped += 1 }
}

func backUp(_ path: String, as name: String) -> Bool {
    let target = (backupPath as NSString).appendingPathComponent(name)
    do {
        try files.createDirectory(
            atPath: (target as NSString).deletingLastPathComponent,
            withIntermediateDirectories: true)
        if files.fileExists(atPath: target) { try files.removeItem(atPath: target) }
        try files.copyItem(atPath: path, toPath: target)
        return true
    } catch {
        return false
    }
}

/// Removes the wanted elements of one options file as whole lines.
func prune(
    option name: String,
    wants:
        @escaping (_ element: String, _ attributes: [String: String], _ ancestors: [String: String])
        -> String?
) {
    let path = ((settingsPath as NSString).appendingPathComponent("options") as NSString)
        .appendingPathComponent(name)
    guard let data = files.contents(atPath: path), let text = String(data: data, encoding: .utf8)
    else { return }
    let finder = ElementFinder(wants: wants)
    let parser = XMLParser(data: data)
    parser.delegate = finder
    guard parser.parse() else {
        report("skipped", name, "does not parse")
        return
    }
    guard !finder.found.isEmpty else { return }

    var lines = text.components(separatedBy: "\n")
    var drop = IndexSet()
    for element in finder.found {
        let first = lines[element.startLine - 1].trimmingCharacters(in: .whitespaces)
        let last = lines[element.endLine - 1].trimmingCharacters(in: .whitespaces)
        let wholeLines =
            first.hasPrefix("<\(element.name) ")
            && (element.startLine == element.endLine
                ? first.hasSuffix("/>") && first.filter({ $0 == "<" }).count == 1
                : last == "</\(element.name)>")
        guard wholeLines else {
            report("skipped", name, "\(element.label) is not on lines of its own")
            return
        }
        drop.insert(integersIn: (element.startLine - 1)..<element.endLine)
    }
    for index in drop.reversed() { lines.remove(at: index) }
    let pruned = Data(lines.joined(separator: "\n").utf8)
    guard parses(pruned) else {
        report("skipped", name, "would not parse after the change")
        return
    }
    if !dryRun {
        guard backUp(path, as: "options/\(name)") else {
            report("skipped", name, "no backup copy")
            return
        }
        do { try pruned.write(to: URL(fileURLWithPath: path), options: .atomic) } catch {
            report("skipped", name, "not written: \(error.localizedDescription)")
            return
        }
    }
    for element in finder.found { report("removed", name, element.label) }
}

prune(option: "trusted-paths.xml") { element, attributes, ancestors in
    guard element == "entry", ancestors["component"] == "Trusted.Paths",
        let key = attributes["key"],
        isExpiredSelfTestPath(key, as: .project)
    else { return nil }
    return key
}
prune(option: "recentProjects.xml") { element, attributes, ancestors in
    guard ancestors["component"] == "RecentProjectsManager" else { return nil }
    if element == "entry", let key = attributes["key"], isExpiredSelfTestPath(key, as: .project) {
        return key
    }
    if element == "option", attributes["name"] == "lastOpenedProject",
        let value = attributes["value"],
        isExpiredSelfTestPath(value, as: .project)
    {
        return "lastOpenedProject \(value)"
    }
    return nil
}
prune(option: "externally-opened-files.xml") { element, attributes, ancestors in
    guard element == "option", ancestors["component"] == "ExternallyOpenedFiles",
        attributes["name"] == nil,
        let value = attributes["value"], isExpiredSelfTestPath(value, as: .file)
    else { return nil }
    return value
}

// Workspace files: one per project the IDE opened, named by its projectWorkspaceId.
let workspace = (settingsPath as NSString).appendingPathComponent("workspace")
for name in ((try? files.contentsOfDirectory(atPath: workspace)) ?? []).sorted()
where name.hasSuffix(".xml") {
    let path = (workspace as NSString).appendingPathComponent(name)
    guard let data = files.contents(atPath: path) else { continue }
    let finder = ElementFinder { _, _, _ in nil }
    let parser = XMLParser(data: data)
    parser.delegate = finder
    guard parser.parse(), !finder.rootURLs.isEmpty else { continue }
    let roots = finder.rootURLs.map {
        $0.hasPrefix("file://") ? String($0.dropFirst("file://".count)) : $0
    }
    guard roots.allSatisfy({ isExpiredSelfTestPath($0, as: .file) }) else { continue }
    if !dryRun {
        guard backUp(path, as: "workspace/\(name)") else {
            report("skipped", "workspace/\(name)", "no backup copy")
            continue
        }
        do { try files.removeItem(atPath: path) } catch {
            report("skipped", "workspace/\(name)", "not removed: \(error.localizedDescription)")
            continue
        }
    }
    report("removed", "workspace/\(name)", roots.joined(separator: " "))
}

// The ledger keeps what a run in progress still holds.
if !dryRun, files.fileExists(atPath: ledgerPath) {
    var seen = Set<LedgerEntry>()
    let kept = ledger.filter { files.fileExists(atPath: $0.path) && seen.insert($0).inserted }
    let text = kept.map { "\($0.kind.rawValue)\t\($0.path)\n" }.joined()
    try? Data(text.utf8).write(to: URL(fileURLWithPath: ledgerPath), options: .atomic)
}

print("summary\tremoved \(removed)\tskipped \(skipped)")
exit(skipped == 0 ? 0 : 1)
