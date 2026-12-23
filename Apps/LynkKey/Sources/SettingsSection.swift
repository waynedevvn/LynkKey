import AppKit
import SwiftUI

/// The pages of the Settings window (docs/internal/UI.md), in sidebar order.
enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case updates
    case typing
    case smart
    case apps
    case writing
    case services
    case personal

    var id: String { rawValue }

    /// The groups of the sidebar. The first is the app itself, as the account is in System
    /// Settings.
    static let groups: [[SettingsSection]] = [
        [.updates], [.typing, .smart, .apps], [.writing, .services, .personal],
    ]

    var title: String { String(localized: titleResource) }

    /// The title as a catalog entry: the sidebar row and the page title.
    var titleResource: LocalizedStringResource {
        switch self {
        case .updates: "General"
        case .typing: "Typing"
        case .smart: "Smart Typing"
        case .apps: "Apps"
        case .writing: "Writing with AI"
        case .services: "AI Services"
        case .personal: "Your Style"
        }
    }

    var symbol: String {
        switch self {
        case .updates: "gearshape.fill"
        case .typing: "keyboard.fill"
        case .smart: "wand.and.stars"
        case .apps: "square.grid.2x2.fill"
        case .writing: "square.and.pencil"
        case .services: "sparkles"
        case .personal: "person.fill"
        }
    }

    var tileColor: NSColor {
        switch self {
        case .updates: .systemGray
        case .typing: .systemBlue
        case .smart: .systemPurple
        case .apps: .systemOrange
        case .writing: .systemIndigo
        case .services: .systemPink
        case .personal: .systemTeal
        }
    }

    /// The section's visible words the sidebar search matches besides the title, as catalog
    /// entries, so the search works in the language shown.
    var keywordResources: [LocalizedStringResource] {
        switch self {
        case .typing:
            [
                "Preview", "Typing method", "Telex", "VNI", "Simple Telex", "Tone mark placement",
                "Modern", "Classic", "Free mark placement", "Input source shortcut",
                "Switch Vietnamese ↔ English",
            ]
        case .smart:
            [
                "Restore non-Vietnamese words", "Add marks to typed words", "Advanced",
                "Consonant shortcuts", "Allow consonants z, f, w, j",
            ]
        case .apps:
            ["App rules", "Add App", "Underline", "No Underline", "Suggested", "Turn On Underline"]
        case .writing:
            [
                "Refine and translate", "Use AI from", "While you write", "Check spelling",
                "Check grammar", "Suggest the next words", "Apps AI can read",
                "Writing in English",
            ]
        case .services:
            ["Add Service…", "API key", "Model", "This Mac"]
        case .personal:
            ["How you write", "Your words"]
        case .updates:
            // The update rows exist only on a build with an updater (D7).
            (UpdaterConfiguration.isConfiguredForThisApp
                ? [
                    "Check for Updates…", "Automatically check for updates", "Release channel",
                    "Beta", "Stable",
                ] : [])
                + [
                    "Version", "Wrong text in an app", "Report a Problem…",
                    "Remove Lynk Key from this Mac",
                    "Uninstall…", "Privacy",
                ]
        }
    }

    /// Matches the words as shown, ignoring case and diacritics (`searchContains`).
    func matches(_ query: String) -> Bool {
        matches(query) { String(localized: $0) }
    }

    /// `localize` turns a catalog entry into the shown words; tests pick the language.
    func matches(_ query: String, localize: (LocalizedStringResource) -> String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        let words = ([titleResource] + keywordResources).map(localize)
        return words.contains { $0.searchContains(query) }
    }
}

extension String {
    /// Whether `query` occurs in the string, ignoring case and diacritics, as people type
    /// without marks. "đ" also reads as "d": it is a letter of its own, which diacritic
    /// folding keeps.
    func searchContains(_ query: String) -> Bool {
        func fold(_ s: String) -> String {
            s.folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil
            )
            .replacingOccurrences(of: "đ", with: "d")
        }
        return fold(self).contains(fold(query))
    }
}
