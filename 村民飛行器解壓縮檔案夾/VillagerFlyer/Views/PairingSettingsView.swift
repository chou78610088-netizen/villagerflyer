import SwiftUI
import UniformTypeIdentifiers

struct PairingSettingsView: View {
    @EnvironmentObject private var controller: LocationSimulationController
    @EnvironmentObject private var tunnelManager: LocalTunnelManager

    @State private var pairingInfo: PairingFileInfo? = PairingStorage.loadMetadata()
    @State private var showingImporter: Bool = false
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("執行引擎模式") {
                    Toggle("預覽測試模式（不需接裝置通道）", isOn: $controller.usePreviewEngine)
                    Text("關閉預覽模式後，將改由 RemoteXPC + 本機 VPN 通道對系統注入位置（需依 README 完成 idevice 整合）。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("本機 VPN 通道 (Local Tunnel)") {
                    HStack {
                        Text("通道狀態")
                        Spacer()
                        Text(tunnelManager.statusText)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Button("啟動通道") {
                            tunnelManager.startTunnel()
                        }
                        Spacer()
                        Button("中斷通道", role: .destructive) {
                            tunnelManager.stopTunnel()
                        }
                    }

                    if let error = tunnelManager.lastError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section("RPPairing 配對檔") {
                    if let info = pairingInfo {
                        LabeledContent("檔名", value: info.fileName)
                        LabeledContent("大小", value: "\(info.byteCount) bytes")
                        LabeledContent("匯入時間", value: info.importedAt.formatted(date: .abbreviated, time: .shortened))
                        Button("清除配對檔", role: .destructive) {
                            PairingStorage.clearPairingData()
                            pairingInfo = nil
                        }
                    } else {
                        Text("尚未匯入 RPPairing 配對檔")
                            .foregroundStyle(.secondary)
                    }

                    Button("匯入 RPPairing 檔案 (.plist)") {
                        showingImporter = true
                    }
                }
            }
            .navigationTitle("設定與配對")
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.propertyList, .data],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .alert("配對檔狀態", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("確定", role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                pairingInfo = try PairingStorage.savePairingData(data, originalName: url.lastPathComponent)
                alertMessage = "配對檔匯入成功！"
            } catch {
                alertMessage = "匯入失敗：\(error.localizedDescription)"
            }
        case .failure(let error):
            alertMessage = "選取檔案失敗：\(error.localizedDescription)"
        }
    }
}
