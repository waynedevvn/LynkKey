/// Apps whose windows show a conversation above the field the user writes in.
public enum ChatApps {
    /// - Parameter app: a bundle ID, or the file name of a Windows program in small letters.
    public static func contains(_ app: String) -> Bool {
        mac.contains(app) || windows.contains(app)
    }

    private static let mac: Set<String> = [
        "ru.keepcoder.Telegram", "org.telegram.desktop", "com.hnc.Discord", "com.vng.zalo",
        "com.tinyspeck.slackmacgap", "com.apple.MobileSMS", "net.whatsapp.WhatsApp",
        "com.facebook.archon", "com.microsoft.teams2", "com.anthropic.claudefordesktop",
        "com.openai.chat", "com.viber.osx", "jp.naver.line.mac",
        "org.whispersystems.signal-desktop",
    ]

    /// The program that owns the window: the page of an app may run in one of its own
    /// (msedgewebview2.exe), which many apps share.
    private static let windows: Set<String> = [
        "telegram.exe", "unigram.exe", "discord.exe", "discordptb.exe", "discordcanary.exe",
        "zalo.exe", "slack.exe", "whatsapp.exe", "whatsapp.root.exe", "messenger.exe",
        "ms-teams.exe", "teams.exe", "claude.exe", "chatgpt.exe", "viber.exe", "line.exe",
        "signal.exe",
    ]
}
