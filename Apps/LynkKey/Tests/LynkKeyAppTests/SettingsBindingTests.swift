import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

// The Settings window's key-path bindings read off the main thread, as SwiftUI's
// asynchronous rendering reads them (`UpdatesModel.channel`); a window that is never shown
// renders on the main thread only.

/// `binding`'s value read on a new thread.
func readOffMain<Value: Sendable>(_ binding: Binding<Value>) async -> Value {
    let box = UncheckedBox(binding)
    return await withCheckedContinuation { continuation in
        Thread.detachNewThread { continuation.resume(returning: box.value.wrappedValue) }
    }
}

@MainActor
@Suite("Settings window bindings off the main thread")
struct SettingsBindingTests {
    @Test("the update channel: read off the main thread, set by the early versions switch")
    func earlyVersions() async {
        let channels = ReleaseChannels(store: FakeChannelStore())
        channels.appcastLoaded(itemChannels: Feed.withStable)
        let updates = UpdatesModel(backend: FakeUpdater(), channels: channels)
        @Bindable var bindable = updates
        #expect(await readOffMain($bindable.getsEarlyVersions) == false)
        $bindable.getsEarlyVersions.wrappedValue = true
        #expect(updates.channel == .beta)
    }

    @Test("the apps the AI may read: one switch an app, in the order chosen")
    func aiApps() {
        var settings = LynkKeySettings()
        settings[aiReads: "b"] = true
        settings[aiReads: "a"] = true
        settings[aiReads: "b"] = true
        #expect(settings.aiApps == ["a", "b"])
        settings[aiReads: "a"] = false
        #expect(settings.aiApps == ["b"])
        settings.pointsOutMistakes = true
        #expect(settings.checkSpelling && settings.checkGrammar)
    }
}

@Suite("Whose key it is")
struct ServicePresetTests {
    @Test(
        "told by how it begins, or not at all",
        arguments: [
            ("sk-ant-api03-x", ServicePreset.claude), (" sk-or-v1-x", .openRouter),
            ("AIzaSyx", .gemini), ("sk-proj-x", .openAI), ("sk-0123456789abcdef", nil), ("", nil),
        ])
    func guess(key: String, preset: ServicePreset?) {
        #expect(ServicePreset.guess(key) == preset)
    }

    @Test("every known service has an address text may go to, and a model")
    func complete() {
        for preset in ServicePreset.allCases {
            let service = AIService(
                name: preset.name, address: preset.address, model: preset.models.first ?? "")
            #expect(service.url != nil && !service.model.isEmpty)
            #expect(ServicePreset.of(service) == preset)
        }
    }
}
