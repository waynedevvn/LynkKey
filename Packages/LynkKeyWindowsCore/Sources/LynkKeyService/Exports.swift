// The C interface of LynkKeyService.dll, used by Apps/LynkKeyWindows/App/Core.cs. Text is UTF-8
// that ends in 0; the caller gives back what it got with `lks_free`. The functions from
// `lks_ai_service` on wait for an AI service or the word list, so they are not for the thread of a
// window.

import Foundation
import LynkKeyEngine
import LynkKeyRefine
import LynkKeyShared
import LynkKeyWindowsCore

struct NoKeys: KeyStoring {
    func key(for service: AIService) -> String? { nil }
    func keep(_ key: String, for service: AIService) -> Bool { false }
    func remove(_ id: String) {}
}

private let keys: any KeyStoring = {
    #if os(Windows)
        CredentialKeys()
    #else
        NoKeys()
    #endif
}()

private let service = Service(
    keys: keys, phrases: ProcessInfo.processInfo.environment["LYNKKEY_PHRASES"])

private func give(_ text: String) -> UnsafeMutablePointer<UInt8> {
    let bytes = Array(text.utf8) + [0]
    let copy = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count)
    copy.initialize(from: bytes, count: bytes.count)
    return copy
}

/// Written once before `done` is signalled, and read after it.
private final class Answer: @unchecked Sendable {
    let done = DispatchSemaphore(value: 0)
    var text = ""
}

private func wait(_ work: @escaping @Sendable () async -> String) -> String {
    let answer = Answer()
    Task.detached {
        answer.text = await work()
        answer.done.signal()
    }
    answer.done.wait()
    return answer.text
}

@_cdecl("lks_free")
public func free(_ text: UnsafeMutablePointer<UInt8>?) { text?.deallocate() }

/// The settings as this version reads them, every key present.
@_cdecl("lks_settings")
public func settings(_ json: UnsafePointer<CChar>) -> UnsafeMutablePointer<UInt8> {
    give(Service.json(Service.settings(String(cString: json))))
}

/// What the text service reads from the registry.
@_cdecl("lks_options")
public func options(_ json: UnsafePointer<CChar>) -> UInt32 {
    Service.options(Service.settings(String(cString: json))).rawValue
}

/// What `keys` give with these settings.
@_cdecl("lks_preview")
public func preview(
    _ json: UnsafePointer<CChar>, _ keys: UnsafePointer<CChar>
) -> UnsafeMutablePointer<UInt8> {
    let settings = Service.settings(String(cString: json))
    return give(TypingPreview.type(String(cString: keys), options: settings.engineOptions))
}

/// The services that need only a key: name, address, models and the page where a key is made.
@_cdecl("lks_presets")
public func presets() -> UnsafeMutablePointer<UInt8> {
    struct Preset: Encodable {
        var name: String
        var address: String
        var models: [String]
        var keyPage: String
    }
    return give(
        Service.json(
            ServicePreset.allCases.map {
                Preset(
                    name: $0.name, address: $0.address, models: $0.models,
                    keyPage: $0.keyPage.absoluteString)
            }))
}

/// The `Service.Offer` for a text, which the user selected or else stands where the caret is.
/// `isSelected` and `hasCopied` are 0 or 1.
@_cdecl("lks_offer")
public func offer(
    _ json: UnsafePointer<CChar>, _ text: UnsafePointer<CChar>, _ isSelected: Int32,
    _ hasCopied: Int32
) -> UnsafeMutablePointer<UInt8> {
    let settings = Service.settings(String(cString: json))
    return give(
        Service.json(
            Service.offer(
                String(cString: text), isSelected: isSelected != 0, hasCopied: hasCopied != 0,
                settings: settings)))
}

/// Answers an `AIServiceRequest` with an `AIServiceReply`.
@_cdecl("lks_ai_service")
public func aiService(_ request: UnsafePointer<CChar>) -> UnsafeMutablePointer<UInt8> {
    let request = String(cString: request)
    return give(
        wait {
            guard
                let request = try? JSONDecoder().decode(
                    AIServiceRequest.self, from: Data(request.utf8))
            else { return Service.json(AIServiceReply.failed(.failed)) }
            return Service.json(await ServiceDesk(keys: keys).answer(request))
        })
}

/// Answers a `Service.Job` with a `Service.Reply`.
@_cdecl("lks_write")
public func write(
    _ json: UnsafePointer<CChar>, _ job: UnsafePointer<CChar>
) -> UnsafeMutablePointer<UInt8> {
    let settings = Service.settings(String(cString: json))
    let job = String(cString: job)
    return give(wait { Service.json(await service.run(job, settings: settings)) })
}

/// The words of a text that the dictionaries of Windows are to be asked about: an array.
@_cdecl("lks_unknown_words")
public func unknownWords(_ text: UnsafePointer<CChar>) -> UnsafeMutablePointer<UInt8> {
    let text = String(cString: text)
    return give(wait { Service.json(await service.unknown(in: text)) })
}

/// Answers a `Service.Check` with an array of `Mistake`, or null when nothing was looked at.
@_cdecl("lks_mistakes")
public func mistakes(
    _ json: UnsafePointer<CChar>, _ check: UnsafePointer<CChar>
) -> UnsafeMutablePointer<UInt8> {
    let settings = Service.settings(String(cString: json))
    let check = String(cString: check)
    return give(wait { Service.json(await service.mistakes(check, settings: settings)) })
}
