import Foundation

struct PairingFileInfo: Codable, Equatable {
    let fileName: String
    let importedAt: Date
    let byteCount: Int
    let isValidPlist: Bool
}

final class PairingStorage {
    static let appGroupID = "group.com.yourname.villagerflyer"
    private static let fileName = "device_rppairing.plist"
    private static let metadataKey = "pairing_metadata_v1"

    private static var sharedContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    static func savePairingData(_ data: Data, originalName: String) throws -> PairingFileInfo {
        let isValid = (try? PropertyListSerialization.propertyList(from: data, format: nil)) != nil
        guard isValid else {
            throw NSError(domain: "PairingStorage", code: 1001, userInfo: [
                NSLocalizedDescriptionKey: "檔案格式無效，請確認匯入的是 RPPairing plist 檔案。"
            ])
        }

        if let containerURL = sharedContainerURL {
            let targetURL = containerURL.appendingPathComponent(fileName)
            try data.write(to: targetURL, options: .atomic)
        }

        let info = PairingFileInfo(
            fileName: originalName,
            importedAt: Date(),
            byteCount: data.count,
            isValidPlist: true
        )
        if let encoded = try? JSONEncoder().encode(info) {
            UserDefaults.standard.set(encoded, forKey: metadataKey)
        }
        return info
    }

    static func loadMetadata() -> PairingFileInfo? {
        guard let data = UserDefaults.standard.data(forKey: metadataKey) else { return nil }
        return try? JSONDecoder().decode(PairingFileInfo.self, from: data)
    }

    static func clearPairingData() {
        if let containerURL = sharedContainerURL {
            let targetURL = containerURL.appendingPathComponent(fileName)
            try? FileManager.default.removeItem(at: targetURL)
        }
        UserDefaults.standard.removeObject(forKey: metadataKey)
    }
}
