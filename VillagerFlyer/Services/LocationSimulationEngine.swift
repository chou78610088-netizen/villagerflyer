import Foundation
import CoreLocation
import Darwin
#if canImport(IDevice)
import IDevice
#elseif canImport(idevice)
import idevice
#endif

protocol LocationSimulationEngine {
    func setLocation(latitude: Double, longitude: Double) async throws
    func clearSimulatedLocation() async throws
}

final class PreviewSimulationEngine: LocationSimulationEngine {
    func setLocation(latitude: Double, longitude: Double) async throws {
        try await Task.sleep(nanoseconds: 50_000_000)
        print("[PreviewEngine] SimulateLocation -> \(latitude), \(longitude)")
    }

    func clearSimulatedLocation() async throws {
        try await Task.sleep(nanoseconds: 50_000_000)
        print("[PreviewEngine] ClearSimulatedLocation")
    }
}

final class RemoteXPCLocationEngine: LocationSimulationEngine {
    enum EngineError: LocalizedError {
        case missingPairingFile
        case invalidTunnelAddress
        case pairingReadFailed
        case tunnelConnectFailed
        case rsdConnectFailed
        case serviceCreateFailed
        case locationSetFailed
        case locationClearFailed

        var errorDescription: String? {
            switch self {
            case .missingPairingFile:
                return "尚未匯入 RPPairing 配對檔，請先至「設定與配對」匯入。"
            case .invalidTunnelAddress:
                return "隧道 IP 格式無效（預設應為 10.7.0.1）。"
            case .pairingReadFailed:
                return "讀取 RPPairing 配對檔失敗，請確認檔案格式是否正確。"
            case .tunnelConnectFailed:
                return "無法建立本機開發者隧道：請確認已開啟 LocalDevVPN 且已開啟「開發者模式」。"
            case .rsdConnectFailed:
                return "RemoteXPC (RSD) 握手失敗，請重新切換 LocalDevVPN 後再試。"
            case .serviceCreateFailed:
                return "無法啟動系統位置模擬服務 (DVT)，請確認開發者模式已啟用。"
            case .locationSetFailed:
                return "寫入模擬經緯度失敗。"
            case .locationClearFailed:
                return "清除模擬定位失敗。"
            }
        }
    }

    private let queue = DispatchQueue(label: "com.villagerflyer.idevice.serial")
    private var pairingHandle: OpaquePointer?
    private var adapterHandle: OpaquePointer?
    private var handshakeHandle: OpaquePointer?
    private var remoteServerHandle: OpaquePointer?
    private var locationSimHandle: OpaquePointer?

    func setLocation(latitude: Double, longitude: Double) async throws {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    try self.setLocationWithRetry(latitude: latitude, longitude: longitude)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func setLocationWithRetry(latitude: Double, longitude: Double) throws {
        for attempt in 0..<2 {
            do {
                try self.ensureConnected()
                guard let sim = self.locationSimHandle else {
                    throw EngineError.serviceCreateFailed
                }
                if let err = location_simulation_set(sim, latitude, longitude) {
                    idevice_error_free(err)
                    self.cleanup()
                    if attempt == 0 {
                        Thread.sleep(forTimeInterval: 0.35)
                        continue
                    }
                    throw EngineError.locationSetFailed
                }
                return
            } catch {
                self.cleanup()
                if attempt == 0 {
                    Thread.sleep(forTimeInterval: 0.35)
                    continue
                }
                throw error
            }
        }
    }

    func clearSimulatedLocation() async throws {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    try self.ensureConnected()
                    guard let sim = self.locationSimHandle else {
                        throw EngineError.serviceCreateFailed
                    }
                    if let err = location_simulation_clear(sim) {
                        idevice_error_free(err)
                        self.cleanup()
                        throw EngineError.locationClearFailed
                    }
                    self.cleanup()
                    continuation.resume()
                } catch {
                    self.cleanup()
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func ensureConnected() throws {
        if locationSimHandle != nil { return }

        guard let pairingURL = PairingStorage.pairingFileURL(),
              FileManager.default.fileExists(atPath: pairingURL.path) else {
            throw EngineError.missingPairingFile
        }

        let tunnelIP = UserDefaults.standard.string(forKey: "tunnel_ip") ?? "10.7.0.1"
        let tunnelPort = UInt16(UserDefaults.standard.integer(forKey: "tunnel_port"))
        let port: UInt16 = tunnelPort > 0 ? tunnelPort : 49152

        var pairing: OpaquePointer?
        if let err = pairingURL.path.withCString({ rp_pairing_file_read($0, &pairing) }) {
            idevice_error_free(err)
            throw EngineError.pairingReadFailed
        }
        guard let pairing else { throw EngineError.pairingReadFailed }
        self.pairingHandle = pairing

        var addrIn = sockaddr_in()
        addrIn.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addrIn.sin_family = sa_family_t(AF_INET)
        addrIn.sin_port = port.bigEndian
        guard inet_pton(AF_INET, tunnelIP, &addrIn.sin_addr) == 1 else {
            cleanup()
            throw EngineError.invalidTunnelAddress
        }

        var adapter: OpaquePointer?
        var handshake: OpaquePointer?
        let addrLen = idevice_socklen_t(MemoryLayout<sockaddr_in>.size)

        let tunnelErr: UnsafeMutablePointer<IdeviceFfiError>? = withUnsafePointer(to: &addrIn) { ptr in
            ptr.withMemoryRebound(to: idevice_sockaddr.self, capacity: 1) { sockPtr in
                "VillagerFlyer".withCString { hostPtr in
                    tunnel_create_rppairing(
                        sockPtr,
                        addrLen,
                        hostPtr,
                        pairing,
                        { _ in nil },
                        nil,
                        &adapter,
                        &handshake
                    )
                }
            }
        }

        if let err = tunnelErr {
            idevice_error_free(err)
            cleanup()
            throw EngineError.tunnelConnectFailed
        }
        guard let adapter, let handshake else {
            cleanup()
            throw EngineError.tunnelConnectFailed
        }
        self.adapterHandle = adapter
        self.handshakeHandle = handshake

        var server: OpaquePointer?
        if let err = remote_server_connect_rsd(adapter, handshake, &server) {
            idevice_error_free(err)
            cleanup()
            throw EngineError.rsdConnectFailed
        }
        guard let server else {
            cleanup()
            throw EngineError.rsdConnectFailed
        }
        self.remoteServerHandle = server

        var sim: OpaquePointer?
        if let err = location_simulation_new(server, &sim) {
            idevice_error_free(err)
            cleanup()
            throw EngineError.serviceCreateFailed
        }
        guard let sim else {
            cleanup()
            throw EngineError.serviceCreateFailed
        }
        self.locationSimHandle = sim
    }

    private func cleanup() {
        if let sim = locationSimHandle {
            location_simulation_free(sim)
            locationSimHandle = nil
        }
        if let server = remoteServerHandle {
            remote_server_free(server)
            remoteServerHandle = nil
        }
        if let handshake = handshakeHandle {
            rsd_handshake_free(handshake)
            handshakeHandle = nil
        }
        if let adapter = adapterHandle {
            adapter_free(adapter)
            adapterHandle = nil
        }
        if let pairing = pairingHandle {
            rp_pairing_file_free(pairing)
            pairingHandle = nil
        }
    }
}