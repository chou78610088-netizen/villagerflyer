# 村民飛行器 (iOS SwiftUI + Local Tunnel 專案架構)

這是一個參考 **LocationLab** 架構設計的 iOS SwiftUI 定位控制 App 專案範本，包含：
1. **地圖選點與搜尋（MapKit + MKLocalSearch）**：點擊地圖或搜尋地標設定目標經緯度。
2. **路線模擬引擎（RouteRunner）**：支援單點傳送、多路點路線規劃、移動速度調整（步行／騎車／開車）與「呼吸變速」隨機微調。
3. **RPPairing 配對檔匯入器**：可匯入由 `idevice_pair`（或 iOS 27 本機配對）產生的 `RPPairing` 憑證檔並存於 App Group。
4. **本機 VPN 通道骨架（`NETunnelProviderManager` + `NEPacketTunnelProvider`）**：控制本機虛擬網卡通道的啟停。

---

## 重要技術說明（編譯與底層協定）

1. **需要 macOS + Xcode 編譯與簽章**：
   - 建立新的 Xcode Project（iOS App, SwiftUI），並新增一個 **Network Extension (Packet Tunnel)** Target（命名為 `LocalTunnelExtension`）。
   - 將本資料夾內的對應檔案加入兩個 Target 中。
   - 在 Apple Developer 帳號下為兩個 Target 啟用 **App Groups**（例如 `group.com.yourname.villagerflyer`）與 **Network Extensions (Packet Tunnel)** 權限。
2. **串接底層 RemoteXPC / DVT 協定**：
   - 本專案的 `LocationSimulationEngine.swift` 已定義好完整的控制介面，並內建可在 Xcode 預覽／模擬器測試的 `PreviewSimulationEngine`。
   - 若要對**實體未越獄 iPhone** 發送系統級 `SimulateLocation` 指令，請將開源的 Rust/C 函式庫（如 `idevice` / `jkcoxson/idevice`）編譯為 XCFramework 匯入專案，並在 `RemoteXPCLocationEngine` 類別中呼叫其 `RemotePairing` 與 `LocationSimulation` API。
3. **取得 RPPairing 配對檔**：
   - **iOS 17–26**：使用電腦端開源工具 `idevice_pair` 選擇 **Remote pairing (RPPairing)** 模式產生配對檔，AirDrop 至手機後於 App 的「設定與配對」頁匯入。
   - **iOS 27+**：可於 iPhone「設定 → 隱私權與安全性 → 開發者模式」搭配本機配對流程取得 `RPPairing` 檔。
