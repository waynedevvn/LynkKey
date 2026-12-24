#if os(Windows)
    import FoundationEssentials
    import LynkKeyRefine
    import LynkKeyShared
    import WinSDK

    /// The Windows Credential Manager, which encrypts each key for the user who saved it.
    struct CredentialKeys: KeyStoring {
        private struct Kept: Codable {
            var address: String
            var key: String
        }

        private func target(_ id: String) -> [WCHAR] {
            Array("LynkKey/ai-service/\(id)".utf16) + [0]
        }

        func key(for service: AIService) -> String? {
            var found: PCREDENTIALW?
            guard CredReadW(target(service.id), DWORD(CRED_TYPE_GENERIC), 0, &found),
                let found
            else { return nil }
            defer { CredFree(found) }
            let data = Data(
                bytes: found.pointee.CredentialBlob, count: Int(found.pointee.CredentialBlobSize))
            guard let kept = try? JSONDecoder().decode(Kept.self, from: data),
                let url = service.url, kept.address == url.absoluteString
            else { return nil }
            return kept.key
        }

        func keep(_ key: String, for service: AIService) -> Bool {
            guard let url = service.url,
                var data = try? JSONEncoder().encode(Kept(address: url.absoluteString, key: key))
            else { return false }
            var name = target(service.id)
            return name.withUnsafeMutableBufferPointer { name in
                data.withUnsafeMutableBytes { bytes in
                    var credential = CREDENTIALW()
                    credential.Type = DWORD(CRED_TYPE_GENERIC)
                    credential.TargetName = name.baseAddress
                    credential.CredentialBlob = bytes.bindMemory(to: BYTE.self).baseAddress
                    credential.CredentialBlobSize = DWORD(bytes.count)
                    credential.Persist = DWORD(CRED_PERSIST_LOCAL_MACHINE)
                    return CredWriteW(&credential, 0)
                }
            }
        }

        func remove(_ id: String) {
            _ = CredDeleteW(target(id), DWORD(CRED_TYPE_GENERIC), 0)
        }
    }
#endif
