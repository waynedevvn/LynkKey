import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Updates on the page (D7)")
@MainActor
struct UpdatesModelTests {
    @Test("the page follows the updater and writes the switch back")
    func follows() {
        let fake = FakeUpdater()
        let model = UpdatesModel(
            backend: fake, channels: ReleaseChannels(store: FakeChannelStore()))
        #expect(model.canCheck && model.automaticChecks && model.lastCheck == nil)

        let date = Date(timeIntervalSince1970: 1_800_000_000)
        fake.canCheckForUpdates = false
        fake.lastUpdateCheckDate = date
        fake.automaticallyChecksForUpdates = false
        fake.changed?()
        #expect(!model.canCheck && model.lastCheck == date && !model.automaticChecks)
        // Reading the updater's value back does not write it again.
        #expect(!fake.automaticallyChecksForUpdates)

        model.automaticChecks = true
        #expect(fake.automaticallyChecksForUpdates)
    }

    @Test("\"Check for Updates…\" only reaches the updater when a check is allowed")
    func check() {
        let fake = FakeUpdater()
        let model = UpdatesModel(
            backend: fake, channels: ReleaseChannels(store: FakeChannelStore()))
        model.checkForUpdates()
        fake.canCheckForUpdates = false
        model.checkForUpdates()
        #expect(fake.checks == 1)
    }

    @Test("a check asked for in the menu bar waits until Sparkle is done with its own")
    func checkWhenAllowed() {
        let fake = FakeUpdater()
        let model = UpdatesModel(
            backend: fake, channels: ReleaseChannels(store: FakeChannelStore()))
        fake.canCheckForUpdates = false
        model.checkWhenAllowed()
        fake.changed?()
        #expect(fake.checks == 0)
        fake.canCheckForUpdates = true
        fake.changed?()
        fake.changed?()
        #expect(fake.checks == 1)
        model.checkWhenAllowed()
        fake.changed?()
        #expect(fake.checks == 2)
    }

    @Test("last check: none yet, today, yesterday, an earlier day")
    func lastCheckLine() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let locale = Locale(identifier: "en_US_POSIX")
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 15))!
        func line(_ date: Date?) -> String {
            UpdatesModel.lastCheckLine(date, now: now, calendar: calendar, locale: locale)
        }
        // N5: no date is never shown as a time.
        #expect(line(nil) == "Not checked yet")
        let today = calendar.date(
            from: DateComponents(year: 2026, month: 11, day: 17, hour: 9, minute: 41))!
        #expect(line(today).hasPrefix("Last checked: today at "))
        #expect(line(today).contains("9:41"))
        let yesterday = calendar.date(
            from: DateComponents(year: 2026, month: 11, day: 16, hour: 23, minute: 5))!
        #expect(line(yesterday).hasPrefix("Last checked: yesterday at "))
        let earlier = calendar.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 8))!
        let text = line(earlier)
        #expect(text.hasPrefix("Last checked: ") && text.contains("2026") && text.contains(" at "))
    }

    @Test("the Vietnamese wording follows the artboard (\"hôm nay lúc 9:41\")")
    func vietnamese() {
        #expect(Catalog.text("Last checked: %@", "vi") == "Kiểm tra lần cuối: %@")
        #expect(Catalog.text("today at %@", "vi") == "hôm nay lúc %@")
        #expect(Catalog.text("Check for Updates…", "vi") == "Kiểm tra bản mới…")
        #expect(Catalog.text("Automatically check for updates", "vi") == "Tự động kiểm tra bản mới")
    }
}
