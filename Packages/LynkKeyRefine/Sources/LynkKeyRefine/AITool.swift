import Foundation

/// A command-line tool that answers a request with the account the user signed in to. In the
/// order Lynk Key picks one when the user has not: the fastest measured first.
public enum AITool: String, Codable, Sendable, CaseIterable {
    case deepseek, claude, antigravity, codex

    /// The name people know it by.
    public var name: String {
        switch self {
        case .claude: "Claude"
        case .antigravity: "Antigravity"
        case .codex: "Codex"
        case .deepseek: "DeepSeek"
        }
    }

    var command: String {
        switch self {
        case .claude: "claude"
        case .antigravity: "agy"
        case .codex: "codex"
        case .deepseek: "dsh"
        }
    }
}

/// Finds the tools installed on this Mac.
public struct AIToolFinder: Sendable {
    let home: URL
    private let folders: [URL]
    private let loginShell: URL?

    /// Longest wait for the login shell, whose startup files may do anything.
    static let shellTimeout: Duration = .seconds(3)

    /// - Parameters:
    ///   - folders: searched first, in order.
    ///   - loginShell: asked for the tools no folder has; nil asks none.
    init(home: URL, folders: [URL], loginShell: URL?) {
        self.home = home
        self.folders = folders
        self.loginShell = loginShell
    }

    /// The folders the installers use, then the user's shell.
    public static func standard() -> AIToolFinder {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let shell = getpwuid(getuid()).flatMap { $0.pointee.pw_shell }.map { String(cString: $0) }
        return AIToolFinder(
            home: home,
            folders: [home.appendingPathComponent(".local/bin")]
                + ["/opt/homebrew/bin", "/usr/local/bin"].map { URL(fileURLWithPath: $0) }
                + inApps(home: home),
            loginShell: URL(fileURLWithPath: shell ?? "/bin/zsh"))
    }

    /// Command-line tools inside an app, which need not be installed for the Terminal: the
    /// DeepSeek app carries `dsh`.
    private static func inApps(home: URL) -> [URL] {
        [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")].map {
            $0.appendingPathComponent(
                "DeepSeek Harness.app/Contents/Resources/runtime/cli/bin")
        }
    }

    /// Every tool on this Mac, for the user to choose from.
    public func installed() async -> [AITool] {
        let missing = AITool.allCases.filter { inFolders($0) == nil }
        let known = missing.isEmpty ? [:] : await fromShell()
        return AITool.allCases.filter { !missing.contains($0) || known[$0] != nil }
    }

    /// The chosen tool, or the first one installed when none is chosen. A chosen tool that is
    /// gone gives nil: the text must not go to a company the user did not choose.
    func locate(_ chosen: AITool?) async -> (AITool, URL)? {
        let wanted = chosen.map { [$0] } ?? AITool.allCases
        if let first = wanted.first, let url = inFolders(first) { return (first, url) }
        let known = await fromShell()
        for tool in wanted {
            if let url = inFolders(tool) ?? known[tool] { return (tool, url) }
        }
        return nil
    }

    private func inFolders(_ tool: AITool) -> URL? {
        folders.map { $0.appendingPathComponent(tool.command) }.first(where: Self.isExecutable)
    }

    private static func isExecutable(_ url: URL) -> Bool {
        FileManager.default.isExecutableFile(atPath: url.path)
    }

    /// The tools on the PATH of an interactive login shell. Its startup files may print too,
    /// so only lines that are the path of a tool count.
    private func fromShell() async -> [AITool: URL] {
        guard let loginShell else { return [:] }
        let commands = AITool.allCases.map(\.command).joined(separator: " ")
        let output = try? await ChildProcess.run(
            loginShell, ["-l", "-i", "-c", "which -a \(commands)"],
            environment: AIRunner.environment(home: home, tool: loginShell), folder: home,
            input: .init(Data()), timeout: Self.shellTimeout)
        var found: [AITool: URL] = [:]
        for line in String(decoding: output?.out ?? Data(), as: UTF8.self).split(separator: "\n")
        where line.hasPrefix("/") {
            let url = URL(fileURLWithPath: String(line))
            guard let tool = AITool.allCases.first(where: { $0.command == url.lastPathComponent }),
                found[tool] == nil, Self.isExecutable(url)
            else { continue }
            found[tool] = url
        }
        return found
    }
}
