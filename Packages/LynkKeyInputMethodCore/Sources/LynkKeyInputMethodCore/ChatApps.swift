/// Apps whose windows show a conversation above the field the user writes in.
public enum ChatApps {
    public static func contains(_ bundleID: String) -> Bool { known.contains(bundleID) }

    private static let known: Set<String> = [
        "ru.keepcoder.Telegram", "org.telegram.desktop", "com.hnc.Discord", "com.vng.zalo",
        "com.tinyspeck.slackmacgap", "com.apple.MobileSMS", "net.whatsapp.WhatsApp",
        "com.facebook.archon", "com.microsoft.teams2", "com.anthropic.claudefordesktop",
        "com.openai.chat", "com.viber.osx", "jp.naver.line.mac",
        "org.whispersystems.signal-desktop",
    ]
}
