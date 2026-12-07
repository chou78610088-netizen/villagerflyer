import SwiftUI
import UniformTypeIdentifiers

struct PairingSettingsView: View {
    @EnvironmentObject private var controller: LocationSimulationController

    @AppStorage("tunnel_ip") private var tunnelIP: String = "10.7.0.1"
    @AppStorage("tunnel_port") private var tunnelPort: Int = 49152

    @State private var pairingInfo: PairingFileInfo? = PairingStorage.loadMetadata()
    @State private var showingImporter: Bool = false
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("執行引擎模式") {
                    Toggle("預覽測試模式（不改系統 GPS）", isOn: $controller.usePreviewEngine)
                    Text("關閉預覽模式並開啟 LocalDevVPN 後，將透過 RemoteXPC 真正修改整支 iPhone 的 GPS 定位。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("LocalDevVPN 連線設定") {
                    TextField("隧道 IP（預設 10.7.0.1）", text: $tunnelIP)
                        .keyboardType(.decimalPad)
                    TextField("連接埠（預設 49152）", value: $tunnelPort, format: .number)
                        .keyboardType(.numberPad)
                    Text("請先至 App Store 安裝免費的 LocalDevVPN 並開啟 VPN 連線，再回到此處傳送座標。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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

                    Button("從檔案匯入 RPPairing (.plist)") {
                        showingImporter = true
                    }

                    Button("從剪貼簿貼上 RPPairing 內容") {
                        pasteFromClipboard()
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

    private func pasteFromClipboard() {
        guard let text = UIPasteboard.general.string,
              let data = text.data(using: .utf8) else {
            alertMessage = "剪貼簿中沒有文字內容。"
            return
        }
        do {
            pairingInfo = try PairingStorage.savePairingData(data, originalName: "clipboard_rppairing.plist")
            alertMessage = "已從剪貼簿成功匯入配對檔！"
        } catch {
            alertMessage = "匯入失敗：\(error.localizedDescription)"
        }
    }
}
