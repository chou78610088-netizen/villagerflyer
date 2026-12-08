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
    @State private var searchQuery: String = ""
    @State private var selectedPoint: LocationPoint = LocationPoint(
        name: "自訂座標",
        latitude: 22.658796,
        longitude: 120.514961
    )

    @State private var favorites: [LocationPoint] = PointListStorage.load(key: "saved_favorites_v1")
    @State private var history: [LocationPoint] = PointListStorage.load(key: "saved_history_v1")

    @State private var showFavoritesSheet = false
    @State private var showHistorySheet = false
    @State private var showRouteSheet = false
    @State private var showSettingsSheet = false

    private var isFavorited: Bool {
        favorites.contains {
            abs($0.latitude - selectedPoint.latitude) < 0.00001 &&
            abs($0.longitude - selectedPoint.longitude) < 0.00001
        }
    }

    var body: some View {
        ZStack {
            // 100% 滿版全螢幕地圖
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    Marker(selectedPoint.name, coordinate: selectedPoint.coordinate)
                        .tint(.cyan)

                    if let active = controller.currentSimulatedPoint {
                        Annotation("模擬位置", coordinate: active.coordinate) {
                            ZStack {
                                Circle()
                                    .fill(.teal.opacity(0.3))
                                    .frame(width: 34, height: 34)
                                Circle()
                                    .fill(.teal)
                                    .frame(width: 18, height: 18)
                                    .overlay(Circle().stroke(.white, lineWidth: 2.5))
                            }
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

            // 懸浮介面層
            VStack(spacing: 10) {
                // 頂部：膠囊搜尋列 + 右側設定按鈕
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.blue)
                        TextField("搜尋地點或貼上座標", text: $searchQuery)
                            .submitLabel(.search)
                            .onSubmit { Task { await handleSearchOrCoordinate() } }
                        if !searchQuery.isEmpty {
                            Button {
                                searchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))

                    Button {
                        showSettingsSheet = true
                    } label: {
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

                // 頂部狀態膠囊
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: controller.isSimulating ? "location.fill" : "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(controller.isSimulating ? .green : .orange)
                        Text(controller.isSimulating ? "模擬位置中" : "尚未模擬定位")
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.15), lineWidth: 1))

                    Button {
                        showRouteSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                                .font(.caption2)
                                .foregroundStyle(.cyan)
                            Text(controller.isRouteRunning ? "路線移動中" : "路線模式 (\(waypoints.count))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.15), lineWidth: 1))
                    }

                    Spacer()
                }
                .padding(.horizontal, 14)

                Spacer()

                // 右側圓形懸浮工具列
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        Button {
                            let target = controller.currentSimulatedPoint ?? selectedPoint
                            focusCamera(on: target.coordinate)
                        } label: {
                            Image(systemName: "scope")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.teal)
                                .frame(width: 44, height: 44)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
                        }

                        HStack(spacing: 10) {
                            Button {
                                showFavoritesSheet = true
                            } label: {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(.yellow)
                                    .frame(width: 44, height: 44)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
                            }

                            Button {
                                showHistorySheet = true
                            } label: {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 17))
                                    .foregroundStyle(.teal)
                                    .frame(width: 44, height: 44)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
                            }

                            Button {
                                waypoints.append(selectedPoint)
                                showRouteSheet = true
                            } label: {
                                Image(systemName: "map.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(.blue)
                                    .frame(width: 44, height: 44)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)

                // 底部主控制卡片
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 42, height: 42)
                            Image(systemName: "mappin")
                                .foregroundStyle(.white)
                                .font(.system(size: 18, weight: .bold))
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedPoint.name == "地圖選點" || selectedPoint.name == "自訂座標" ? selectedPoint.formattedCoordinates : selectedPoint.name)
                                .font(.headline)
                                .lineLimit(1)
                            Text(selectedPoint.formattedCoordinates)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                  
