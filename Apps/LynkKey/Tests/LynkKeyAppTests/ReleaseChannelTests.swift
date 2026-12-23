import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

// The release channel (D7; `ReleaseChannels`) without Sparkle: an appcast is the list of
// item channels `SparkleChannelDelegate` passes on, and the store is an in-memory fake.

@MainActor
@Suite("Release channel (D7)")
struct ReleaseChannelTests {
    @Test("before the first appcast: no channel, only the default (stable) channel allowed")
    func beforeFirstLoad() {
        let channels = ReleaseChannels(store: FakeChannelStore())
        #expect(channels.channel == nil && channels.stableReleaseExists == nil)
        // Whatever order Sparkle asks in, this never offers a beta to a future Stable user.
        #expect(channels.allowedAppcastChannels.isEmpty)
        #expect(!channels.canChoose(.stable))
    }

    @Test("installed before any stable release: Beta is the default, Stable is off")
    func defaultBeta() {
        let store = FakeChannelStore()
        let channels = ReleaseChannels(store: store)
        channels.appcastLoaded(itemChannels: Feed.betasOnly)
        #expect(channels.channel == .beta && store.channel == .beta)
        #expect(channels.stableReleaseExists == false && store.stableReleaseExists == false)
        #expect(channels.allowedAppcastChannels == ["beta"])
        #expect(!channels.canChoose(.stable))
        #expect(!channels.choose(.stable))
        #expect(channels.channel == .beta)
    }

    @Test("installed once a stable release exists: Stable is the default")
    func defaultStable() {
        let store = FakeChannelStore()
        let channels = ReleaseChannels(store: store)
        channels.appcastLoaded(itemChannels: Feed.withStable)
        #expect(channels.channel == .stable && store.channel == .stable)
        #expect(channels.stableReleaseExists == true)
        #expect(channels.allowedAppcastChannels == [])
    }

    @Test("a stable release appearing later switches nobody; Stable becomes choosable")
    func noAutoSwitch() {
        let store = FakeChannelStore()
        let first = ReleaseChannels(store: store)
        first.appcastLoaded(itemChannels: Feed.betasOnly)
        first.appcastLoaded(itemChannels: Feed.withStable)
        #expect(first.channel == .beta && first.stableReleaseExists == true)
        #expect(first.canChoose(.stable))
        // Next launch: read back from the store, and still Beta after another load.
        let next = ReleaseChannels(store: store)
        #expect(next.channel == .beta && next.stableReleaseExists == true)
        next.appcastLoaded(itemChannels: Feed.withStable)
        #expect(next.channel == .beta)
    }

    @Test("the user's choice sticks and sets the allowed channels")
    func choose() {
        let store = FakeChannelStore(channel: .beta, stableReleaseExists: true)
        let channels = ReleaseChannels(store: store)
        #expect(channels.choose(.stable))
        #expect(store.channel == .stable && channels.allowedAppcastChannels == [])
        #expect(!channels.choose(.stable))
        channels.appcastLoaded(itemChannels: Feed.withStable)
        #expect(channels.channel == .stable)
        #expect(channels.choose(.beta))
        #expect(store.channel == .beta && channels.allowedAppcastChannels == ["beta"])
    }

    @Test("allowed channels per choice")
    func allowed() {
        #expect(ReleaseChannel.beta.allowedAppcastChannels == ["beta"])
        #expect(ReleaseChannel.stable.allowedAppcastChannels == [])
    }

    @Test("a stable release is an untagged item; other channels and an empty feed are not")
    func stableDetection() {
        func exists(_ items: [String?]) -> Bool? {
            let channels = ReleaseChannels(store: FakeChannelStore())
            channels.appcastLoaded(itemChannels: items)
            return channels.stableReleaseExists
        }
        #expect(exists([nil]) == true)
        #expect(exists(["beta", nil]) == true)
        #expect(exists(["beta"]) == false)
        #expect(exists(["nightly", "beta"]) == false)
        #expect(exists([]) == false)
    }

    @Test("the page passes a change on to the updater, once, and nothing when it is refused")
    func model() {
        let fake = FakeUpdater()
        let channels = ReleaseChannels(store: FakeChannelStore())
        let model = UpdatesModel(backend: fake, channels: channels)
        channels.appcastLoaded(itemChannels: Feed.betasOnly)
        model.chooseChannel(.stable)
        model.chooseChannel(.beta)
        #expect(fake.channelResets == 0)
        channels.appcastLoaded(itemChannels: Feed.withStable)
        model.chooseChannel(.stable)
        model.chooseChannel(.stable)
        #expect(fake.channelResets == 1 && channels.channel == .stable)
    }

    @Test("the Vietnamese wording follows the artboard")
    func vietnamese() {
        #expect(Catalog.text("Release channel", "vi") == "Kênh phát hành")
        #expect(Catalog.text("Beta", "vi") == "Beta")
        #expect(Catalog.text("Stable", "vi") == "Chính thức")
        #expect(
            Catalog.text(
                "Beta: the latest builds, for trying out and giving feedback. There is no stable release yet; once there is, you can choose the Stable channel.",
                "vi")
                == "Beta: bản mới nhất, để dùng thử và góp ý. Chưa có bản chính thức nào; khi có, bạn chọn được kênh Chính thức."
        )
        #expect(
            Catalog.text(
                "Beta: the latest builds, for trying out and giving feedback. Stable: finished releases only. If you switch to Stable, Lynk Key keeps the version you have until a newer stable release comes out.",
                "vi")
                == "Beta: bản mới nhất, để dùng thử và góp ý. Chính thức: chỉ bản đã chốt. Chuyển sang Chính thức thì Lynk Key giữ bản đang dùng tới khi có bản chính thức mới hơn."
        )
    }
}
