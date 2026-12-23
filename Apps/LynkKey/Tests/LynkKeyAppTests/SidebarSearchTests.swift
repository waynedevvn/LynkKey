import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Sidebar search")
struct SidebarSearchTests {
    /// The words as the Vietnamese window shows them, from the app's catalog.
    func vi(_ resource: LocalizedStringResource) -> String { Catalog.text(resource.key, "vi") }

    @Test("case-insensitive, in the words the window shows (English: the catalog's keys)")
    func search() {
        #expect(SettingsSection.typing.matches("typing"))
        #expect(SettingsSection.smart.matches("RESTORE"))
        #expect(SettingsSection.apps.matches("app rules"))
        #expect(SettingsSection.writing.matches("grammar"))
        #expect(SettingsSection.services.matches("api key"))
        #expect(SettingsSection.groups.flatMap(\.self) == SettingsSection.allCases)
        #expect(!SettingsSection.smart.matches("grammar"))
        #expect(!SettingsSection.apps.matches("english"))
        #expect(!SettingsSection.updates.matches("telex"))
        #expect(SettingsSection.allCases.allSatisfy { $0.matches("") })
    }

    @Test("Vietnamese: case- and diacritic-insensitive, đ read as d")
    func searchVietnamese() {
        #expect(SettingsSection.typing.matches("go phim", localize: vi))
        #expect(SettingsSection.smart.matches("khôi phục", localize: vi))
        #expect(SettingsSection.apps.matches("GẠCH CHÂN", localize: vi))
        #expect(SettingsSection.apps.matches("DE XUAT", localize: vi))
        #expect(!SettingsSection.apps.matches("tiếng anh", localize: vi))
        #expect(!SettingsSection.updates.matches("telex", localize: vi))
        // The English words are not shown in Vietnamese, so they do not match there.
        #expect(!SettingsSection.apps.matches("underline", localize: vi))
    }

    @Test("the visible row titles of Apps and Updates & Support are found, in both languages")
    func rowTitles() {
        for query in ["Suggested", "Turn On Underline", "Add App", "underline", "no underline"] {
            #expect(SettingsSection.apps.matches(query), "\(query)")
        }
        for query in ["Uninstall", "Remove Lynk Key from this Mac"] {
            #expect(SettingsSection.updates.matches(query), "\(query)")
        }
        for query in [
            "Đề xuất", "Bật gạch chân", "Thêm ứng dụng", "gạch chân", "de xuat", "co gach chan",
        ] {
            #expect(SettingsSection.apps.matches(query, localize: vi), "\(query)")
        }
        for query in ["Gỡ cài đặt", "Gỡ Lynk Key khỏi máy"] {
            #expect(SettingsSection.updates.matches(query, localize: vi), "\(query)")
        }
    }

    @Test("a query no section matches leaves the sidebar empty (system empty state shown)")
    func noMatch() {
        #expect(SettingsSection.allCases.filter { $0.matches("xyzzy") }.isEmpty)
    }

    @Test("the search jumps to its first match when the page shown no longer matches")
    @MainActor func searchJump() {
        let state = SettingsWindowState(.typing)
        state.query = "underline"
        #expect(state.visibleSections == [.apps])
        state.showFirstMatch()
        #expect(state.section == .apps)
    }

    @Test("no jump while the page shown still matches, nor when nothing matches")
    @MainActor func searchNoJump() {
        let state = SettingsWindowState(.updates)
        state.showFirstMatch()
        #expect(state.section == .updates)
        state.query = "xyzzy"
        state.showFirstMatch()
        #expect(state.section == .updates)
    }
}
