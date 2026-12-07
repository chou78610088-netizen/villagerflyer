import Foundation
import CoreLocation

protocol LocationSimulationEngine {
    func setLocation(latitude: Double, longitude: Double) async throws
    func clearSimulatedLocation() async throws
}

/// 開發預覽與模擬器測試用引擎（僅記錄並驗證指令流，不需實體裝置通道）
final class PreviewSimulationEngine: LocationSimulationEngine {
    func setLocation(latitude: Double, longitude: Double) async throws {
        // 模擬網路/XPC 傳送延遲
        try await Task.sleep(nanoseconds: 50_000_000)
        print("[PreviewEngine] SimulateLocation -> \(latitude), \(longitude)")
    }

    func clearSimulatedLocation() async throws {
        try await Task.sleep(nanoseconds: 50_000_000)
        print("[PreviewEngine] ClearSimulatedLocation -> 恢復真實位置")
    }
}

/// 實體 iPhone 透過 RemoteXPC + DVT SimulateLocation 注入座標的橋接層
/// 需整合開源 idevice / RemotePairing XCFramework 後填入實際 FFI 呼叫
final class RemoteXPCLocationEngine: LocationSimulationEngine {
    enum EngineError: LocalizedError {
        case missingPairingFile
        case notImplementedInTemplate

        var errorDescription: String? {
            switch self {
            case .missingPairingFile:
                return "尚未匯入 RPPairing 配對檔，請先至「設定與配對」匯入。"
            case .notImplementedInTemplate:
                return "目前為範本模式：請依 README 指示連結 idevice XCFramework 以啟用實體裝置 RemoteXPC 注入。"
            }
        }
    }

    func setLocation(latitude: Double, longitude: Double) async throws {
        guard PairingStorage.loadMetadata() != nil else {
            throw EngineError.missingPairingFile
        }
        // TODO: 透過本機 VPN 隧道連接裝置 RSD / DVT SimulateLocation 服務並傳送座標
        throw EngineError.notImplementedInTemplate
    }

    func clearSimulatedLocation() async throws {
        guard PairingStorage.loadMetadata() != nil else {
            throw EngineError.missingPairingFile
        }
        // TODO: 呼叫 DVT SimulateLocation stop / clear
        throw EngineError.notImplementedInTemplate
    }
}
