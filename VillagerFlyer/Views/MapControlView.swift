import SwiftUI
import MapKit

struct MapControlView: View {
    @EnvironmentObject private var controller: LocationSimulationController
    @Binding var waypoints: [LocationPoint]

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 22.658796, longitude: 120.514961),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    )
    @State private var searchQuery = ""
    @State private var selectedPoint = LocationPoint(name: "自訂座標", latitude: 22.658796, longitude: 120.514961)
    @State private var favorites = PointListStorage.load(key: "saved_favorites_v1")
    @State private var history = PointListStorage.load(key: "saved_history_v1")
    @State private var showFavorites = false
    @State private var showHistory = false
    @State private var showRoute = false
    @State private var showRandomWalk = false
    @State private var showSettings = false
    @State private var showFavoriteNameAlert = false
    @State private var favoriteNameInput = ""

    private var isFavorited: Bool {
        favorites.contains {
            abs($0.latitude - selectedPoint.latitude) < 0.00001 &&
            abs($0.longitude - selectedPoint.longitude) < 0.00001
        }
    }

    var body: some View {
        ZStack {
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    Marker(selectedPoint.name, coordinate: selectedPoint.coordinate).tint(.cyan)
                    if let active = controller.currentSimulatedPoint {
                        Annotation("模擬位置", coordinate: active.coordinate) {
                            Circle()
                                .fill(.teal)
                                .frame(width: 18, height: 18)
                                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                        }
                    }
                }
                .mapStyle(.standard)
                .ignoresSafeArea()
                .onTapGesture { screenCoord in
                    if let coord = proxy.convert(screenCoord, from: .local) {
                        selectPoint(name: "地圖選點", lat: coord.latitude, lon: coord.longitude)
                    }
                }
            }

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.blue)
                        TextField("搜尋地點或貼上座標", text: $searchQuery)
                            .submitLabel(.search)
                            .onSubmit { Task { await handleSearchOrCoordinate() } }
                        if !searchQuery.isEmpty {
                            Button { searchQuery = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))

                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)

                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: controller.isSimulating ? "location.fill" : "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(controller.isSimulating ? .green : .orange)
                        Text(controller.isRandomWalking ? "隨機漫步中" : (controller.isSimulating ? "模擬位置中" : "尚未模擬定位"))
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())

                    if controller.isRandomWalking || controller.isRouteRunning {
                        Button {
                            controller.stopRouteOnly()
                        } label: {
                            Label("停止移動", systemImage: "stop.circle.fill")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                    } else {
                        Button { showRoute = true } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                                    .font(.caption2)
                                    .foregroundStyle(.cyan)
                                Text("路線 (\(waypoints.count))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: Capsule())
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)

                Spacer()

                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        Button {
                            focusCamera(on: (controller.currentSimulatedPoint ?? selectedPoint).coordinate)
                        } label: {
                            circleIcon("scope", color: .teal)
                        }
                        HStack(spacing: 10) {
                            Button { showFavorites = true } label: { circleIcon("star.fill", color: .yellow) }
                            Button { showHistory = true } label: { circleIcon("clock.arrow.circlepath", color: .teal) }
                            Button { showRandomWalk = true } label: { circleIcon("figure.walk", color: .cyan) }
                            Button {
                                waypoints.append(selectedPoint)
                                showRoute = true
                            } label: { circleIcon("map.fill", color: .blue) }
                        }
                    }
                }
                .padding(.horizontal, 14)

                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 42, height: 42)
                            .overlay(Image(systemName: "mappin").foregroundStyle(.white).font(.system(size: 18, weight: .bold)))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedPoint.name == "地圖選點" || selectedPoint.name == "自訂座標" ? selectedPoint.formattedCoordinates : selectedPoint.name)
                                .font(.headline)
                                .lineLimit(1)
                            Text(selectedPoint.formattedCoordinates)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { toggleFavorite() } label: {
                            Image(systemName: isFavorited ? "star.fill" : "star")
                                .font(.system(size: 17))
                                .foregroundStyle(isFavorited ? .yellow : .blue)
                                .frame(width: 38, height: 38)
                                .background(Color.white.opacity(0.08), in: Circle())
                        }
                    }

                    if controller.statusMessage != "尚未啟動模擬定位" {
                        Text(controller.statusMessage)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }

                    HStack(spacing: 10) {
                        Button {
                            Task {
                                await controller.teleport(to: selectedPoint)
                                addToHistory(selectedPoint)
                            }
                        } label: {
                            Label("設定位置", systemImage: "paperplane.fill")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing), in: Capsule())
                        }

                        Button {
                            Task { await controller.restoreRealLocation() }
                        } label: {
                            Image(systemName: "location.slash.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(.orange)
                                .frame(width: 48, height: 48)
                                .background(Color.orange.opacity(0.18), in: Circle())
                        }
                    }
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.18), lineWidth: 1))
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
        }
        .alert("加入我的最愛", isPresented: $showFavoriteNameAlert) {
            TextField("輸入地點名稱", text: $favoriteNameInput)
            Button("取消", role: .cancel) { }
            Button("儲存") { saveFavoriteWithCustomName() }
        } message: {
            Text("為 \(selectedPoint.formattedCoordinates) 設定好記的名稱")
        }
        .sheet(isPresented: $showFavorites) {
            PointListSheet(title: "收藏地點", points: $favorites, allowRename: true) { p in
                selectPoint(name: p.name, lat: p.latitude, lon: p.longitude)
                focusCamera(on: p.coordinate)
            }
            .onChange(of: favorites) { _, newValue in
                PointListStorage.save(newValue, key: "saved_favorites_v1")
                if let match = newValue.first(where: {
                    abs($0.latitude - selectedPoint.latitude) < 0.00001 &&
                    abs($0.longitude - selectedPoint.longitude) < 0.00001
                }) {
                    selectedPoint.name = match.name
                }
            }
        }
        .sheet(isPresented: $showHistory) {
            PointListSheet(title: "歷史紀錄", points: $history, allowRename: false) { p in
                selectPoint(name: p.name, lat: p.latitude, lon: p.longitude)
                focusCamera(on: p.coordinate)
            }
            .onChange(of: history) { _, newValue in PointListStorage.save(newValue, key: "saved_history_v1") }
        }
        .sheet(isPresented: $showRandomWalk) {
            RandomWalkView(center: controller.currentSimulatedPoint ?? selectedPoint)
        }
        .sheet(isPresented: $showRoute) { RouteBuilderView(waypoints: $waypoints) }
        .sheet(isPresented: $showSettings) { PairingSettingsView() }
    }

    private func circleIcon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 44, height: 44)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
    }

    private func selectPoint(name: String, lat: Double, lon: Double) {
        selectedPoint = LocationPoint(name: name, latitude: lat, longitude: lon)
    }

    private func focusCamera(on coord: CLLocationCoordinate2D) {
        withAnimation(.easeInOut(duration: 0.35)) {
            cameraPosition = .region(MKCoordinateRegion(center: coord, span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)))
        }
    }

    private func handleSearchOrCoordinate() async {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let parts = trimmed.replacingOccurrences(of: "，", with: ",").split { $0 == "," || $0 == " " }
            .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        if parts.count == 2, (-90...90).contains(parts[0]), (-180...180).contains(parts[1]) {
            selectPoint(name: "貼上座標", lat: parts[0], lon: parts[1])
            focusCamera(on: CLLocationCoordinate2D(latitude: parts[0], longitude: parts[1]))
            return
        }
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = trimmed
        if let res = try? await MKLocalSearch(request: req).start(), let item = res.mapItems.first {
            let c = item.placemark.coordinate
            selectPoint(name: item.name ?? trimmed, lat: c.latitude, lon: c.longitude)
            focusCamera(on: c)
        }
    }

    private func toggleFavorite() {
        if let idx = favorites.firstIndex(where: {
            abs($0.latitude - selectedPoint.latitude) < 0.00001 && abs($0.longitude - selectedPoint.longitude) < 0.00001
        }) {
            favorites.remove(at: idx)
            PointListStorage.save(favorites, key: "saved_favorites_v1")
        } else {
            let genericNames = ["地圖選點", "自訂座標", "貼上座標"]
            favoriteNameInput = genericNames.contains(selectedPoint.name) ? "" : selectedPoint.name
            showFavoriteNameAlert = true
        }
    }

    private func saveFavoriteWithCustomName() {
        let trimmed = favoriteNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "我的最愛" : trimmed
        let saved = LocationPoint(name: finalName, latitude: selectedPoint.latitude, longitude: selectedPoint.longitude)
        selectedPoint = saved
        favorites.insert(saved, at: 0)
        PointListStorage.save(favorites, key: "saved_favorites_v1")
    }

    private func addToHistory(_ point: LocationPoint) {
        history.removeAll { abs($0.latitude - point.latitude) < 0.00001 && abs($0.longitude - point.longitude) < 0.00001 }
        history.insert(point, at: 0)
        if history.count > 30 { history = Array(history.prefix(30)) }
        PointListStorage.save(history, key: "saved_history_v1")
    }
}

private struct PointListSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var points: [LocationPoint]
    let allowRename: Bool
    let onSelect: (LocationPoint) -> Void

    @State private var editingPoint: LocationPoint?
    @State private var renameInput = ""
    @State private var showRenameAlert = false

    var body: some View {
        NavigationStack {
            List {
                if points.isEmpty {
                    Text("目前沒有紀錄").foregroundStyle(.secondary)
                } else {
                    ForEach(points) { point in
                        HStack {
                            Button {
                                onSelect(point)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(point.name).font(.headline).foregroundStyle(.primary)
                                    Text(point.formattedCoordinates).font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if allowRename {
                                Button {
                                    editingPoint = point
                                    renameInput = point.name
                                    showRenameAlert = true
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.blue)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                    .onDelete { points.remove(atOffsets: $0) }
                }
            }
            .navigationTitle(title)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
            .alert("更改名稱", isPresented: $showRenameAlert) {
                TextField("輸入新名稱", text: $renameInput)
                Button("取消", role: .cancel) { editingPoint = nil }
                Button("儲存") {
                    let trimmed = renameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty,
                       let target = editingPoint,
                       let idx = points.firstIndex(where: { $0.id == target.id }) {
                        points[idx].name = trimmed
                    }
                    editingPoint = nil
                }
            }
        }
    }
}

private enum PointListStorage {
    static func save(_ items: [LocationPoint], key: String) {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }
    static func load(key: String) -> [LocationPoint] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let items = try? JSONDecoder().decode([LocationPoint].self, from: data) else { return [] }
        return items
    }
}
