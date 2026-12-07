import Foundation
import NetworkExtension
import Combine

@MainActor
final class LocalTunnelManager: ObservableObject {
    @Published var tunnelStatus: NEVPNStatus = .invalid
    @Published var lastError: String?

    private let bundleIdentifier = "com.yourname.villagerflyer.LocalTunnelExtension"
    private let tunnelTitle = "村民飛行器 Local Tunnel"
    private var manager: NETunnelProviderManager?
    private var statusObserver: NSObjectProtocol?

    init() {
        Task { await loadManager() }
    }

    deinit {
        if let statusObserver {
            NotificationCenter.default.removeObserver(statusObserver)
        }
    }

    var statusText: String {
        switch tunnelStatus {
        case .connected: return "本機通道已連線"
        case .connecting: return "正在建立本機通道..."
        case .disconnected: return "未連線"
        case .disconnecting: return "正在中斷..."
        case .reasserting: return "重新連線中..."
        case .invalid: return "尚未設定 VPN 描述檔"
        @unknown default: return "未知狀態"
        }
    }

    func loadManager() async {
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            if let existing = managers.first {
                self.manager = existing
            } else {
                let newManager = NETunnelProviderManager()
                let proto = NETunnelProviderProtocol()
                proto.providerBundleIdentifier = bundleIdentifier
                proto.serverAddress = "127.0.0.1"
                newManager.protocolConfiguration = proto
                newManager.localizedDescription = tunnelTitle
                newManager.isEnabled = true
                try await newManager.saveToPreferences()
                try await newManager.loadFromPreferences()
                self.manager = newManager
            }
            observeStatus()
        } catch {
            lastError = "無法載入本機 VPN 設定：\(error.localizedDescription)"
        }
    }

    func startTunnel() {
        guard let manager else {
            lastError = "VPN 管理器尚未就緒"
            return
        }
        do {
            try manager.connection.startVPNTunnel()
            lastError = nil
        } catch {
            lastError = "啟動本機通道失敗：\(error.localizedDescription)"
        }
    }

    func stopTunnel() {
        manager?.connection.stopVPNTunnel()
    }

    private func observeStatus() {
        guard let manager else { return }
        tunnelStatus = manager.connection.status
        statusObserver = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: manager.connection,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.tunnelStatus = manager.connection.status
            }
        }
    }
}
