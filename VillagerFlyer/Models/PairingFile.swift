import Foundation

struct PairingFileInfo: Codable, Equatable {
    let fileName: String
    let importedAt: Date
    let byteCount: Int
    let isValidPlist: Bool
}

final class PairingStorage {
    private static let fileName = "device_rppairing.plist"
    private static let metadataKey = "pairing_metadata_v1"

    static func pairingFileURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        return appSupport.appendingPathComponent(fileName)
    }

    static func savePairingData(_ data: Data, originalName: String) throws -> PairingFileInfo {
        let isValid = (try? PropertyListSerialization.propertyList(from: data, format: nil)) != nil
        guard isValid else {
            throw NSError(domain: "PairingStorage", code: 1001, userInfo: [
                NSLocalizedDescriptionKey: "檔案格式無效，請確認匯入的是 RPPairing plist 檔案。"
            ])
        }

        guard let targetURL = pairingFileURL() else {
            throw NSError(domain: "PairingStorage", code: 1002, userInfo: [
                NSLocalizedDescriptionKey: "無法取得 App 儲存目錄。"
            ])
        }
        try data.write(to: targetURL, options: .atomic)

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
        guard let url = pairingFileURL(),
              FileManager.default.fileExists(atPath: url.path),
              let data = UserDefaults.standard.data(forKey: metadataKey) else {
            return nil
        }
        return try? JSONDecoder().decode(PairingFileInfo.self, from: data)
    }

    static func clearPairingData() {
        if let url = pairingFileURL() {
            try? FileManager.default.removeItem(at: url)
        }
        UserDefaults.standard.removeObject(forKey: metadataKey)
    }
}
