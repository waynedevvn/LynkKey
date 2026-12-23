import Foundation
import LynkKeyRefine
import LynkKeyShared

/// The helper run by the Settings window for one question about an AI service
/// (`AIServiceRequest`), instead of waiting for the input method.
enum AIServiceCommand {
    static let keys = KeychainKeys(
        name: (Bundle.main.bundleIdentifier ?? "LynkKeyRefine") + ".ai-service")

    static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
        guard arguments.dropFirst().first == AIServiceRequest.argument else { return }
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let request = try? JSONDecoder().decode(AIServiceRequest.self, from: input) else {
            exit(2)
        }
        Task.detached {
            let reply = await ServiceDesk(keys: keys).answer(request)
            if let data = try? JSONEncoder().encode(reply) {
                try? FileHandle.standardOutput.write(contentsOf: data)
            }
            exit(0)
        }
        dispatchMain()
    }
}
