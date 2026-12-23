import AppKit
import LynkKeyShared
import os

#if canImport(FoundationModels)
    import FoundationModels
#endif

/// Asks the refine helper about an AI service (`AIServiceRequest`): it alone keeps the keys and goes
/// online. The key goes in on stdin, which no other process sees.
enum ServiceHelper {
    static func ask(_ request: AIServiceRequest) async -> AIServiceReply {
        await Task.detached(priority: .userInitiated) { run(request) }.value
    }

    private static let app = Bundle.main.bundleURL.appendingPathComponent(
        "Contents/Library/Helpers/LynkKeyRefine.app")

    /// Has the helper begin (`LynkKeySettings.offersAnywhere`); it leads the user through the
    /// permission when that is missing.
    @MainActor
    static func offerAnywhere() {
        guard let appGroup = SettingsStore.appGroupIdentifier() else { return }
        let name = RefinePort.helperName(appGroup: appGroup)
        RefinePort.send(.offerAnywhere, to: name) {
            RefinePort.send(.offerAnywhere, to: name, waiting: 5)
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            configuration.addsToRecentItems = false
            configuration.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        }
    }

    private static func run(_ request: AIServiceRequest) -> AIServiceReply {
        let process = Process()
        process.executableURL = app.appendingPathComponent("Contents/MacOS/LynkKeyRefine")
        process.arguments = [AIServiceRequest.argument]
        let (input, output) = (Pipe(), Pipe())
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            let question = try JSONEncoder().encode(request)
            try process.run()
            try input.fileHandleForWriting.write(contentsOf: question)
            try input.fileHandleForWriting.close()
            let answer = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return try JSONDecoder().decode(AIServiceReply.self, from: answer)
        } catch {
            Logger.app.error(
                "event=service-helper-failed \(LoggedError.words(error), privacy: .public)")
            return .failed(.failed)
        }
    }
}

/// Whether the AI of this Mac can be used, the one that needs no key (D46).
enum ThisMacAI: Equatable {
    case ready
    /// The user can turn Apple Intelligence on, or it is still loading.
    case off
    /// This Mac or its macOS has none.
    case none

    static var now: ThisMacAI {
        #if canImport(FoundationModels)
            if #available(macOS 26, *) {
                switch SystemLanguageModel.default.availability {
                case .available: return .ready
                case .unavailable(.deviceNotEligible): return .none
                case .unavailable: return .off
                }
            }
        #endif
        return .none
    }
}
