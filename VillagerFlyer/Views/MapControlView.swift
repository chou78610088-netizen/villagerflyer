import SwiftUI
import MapKit

struct MapControlView: View {
    @EnvironmentObject private var controller: LocationSimulationController
    @Binding var waypoints: [LocationPoint]

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 25.033964, longitude: 121.564468),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    )
    @State private var searchQuery: String = ""
    @State private var selectedPoint: LocationPoint? = LocationPoint(
        name: "台北 101",
        latitude: 25.033964,
        longitude: 121.564468
    )
    @State private var latInput: String = "25.033964"
    @State private var lonInput: String = "121.564468"
    @State private var isPanelExpanded: Bool = true

    var body: some View {
        ZStack {
            // 全螢幕地圖底層
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    if let point = selectedPoint {
                        Marker(point.name, coordinate: point.coordinate)
                            .tint(.blue)
                    }
                    if let active = controller.currentSimulatedPoint {
                        Annotation("模擬中", coordinate: active.coordinate) {
                            Circle()
                                .fill(.green)
                                .frame(width: 18, height: 18)
                                .overlay(Circle().stroke(.white, lineWidth: 3))
                        }
                    }
                }
                .mapStyle(.standard)
                .ignoresSafeArea(edges: .top)
                .onTapGesture { screenCoord in
                    if let coord = proxy.convert(screenCoord, from: .local) {
                        updateSelection(name: "地圖選點", lat: coord.latitude, lon: coord.longitude)
                    }
                }
            }

            // 上下懸浮控制層
            VStack {
                // 頂部懸浮搜尋列
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("搜尋地點或地址...", text: $searchQuery)
                        .submitLabel(.search)
                        .onSubmit { Task { await searchPlace() } }
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button("搜尋") {
                        Task { await searchPlace() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                .padding(.horizontal, 14)
                .padding(.top, 6)

                Spacer()

                // 底部懸浮控制卡片
                VStack(spacing: 10) {
                    HStack {
                        Text(controller.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isPanelExpanded.toggle()
                            }
                        } label: {
                            Image(systemName: isPanelExpanded ? "chevron.down.circle.fill" : "chevron.up.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if isPanelExpanded {
                        HStack(spacing: 8) {
                            TextField("緯度", text: $latInput)
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.decimalPad)
                            TextField("經度", text: $lonInput)
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.decimalPad)
                            Button("套用") {
                                if let lat = Double(latInput), let lon = Double(lonInput) {
                                    updateSelection(name: "手動座標", lat: lat, lon: lon)
                                    cameraPosition = .region(
                                        MKCoordinateRegion(
                                            center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                                            span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                                        )
                                    )
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    HStack(spacing: 8) {
                        Button("傳送位置") {
                            guard let point = selectedPoint else { return }
                            Task { await controller.teleport(to: point) }
                        }
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)

                        Button("加路線") {
                            if let point = selectedPoint {
                                waypoints.append(point)
                            }
                        }
                        .buttonStyle(.bordered)

                        Button("恢復真實", role: .destructive) {
                            Task { await controller.restoreRealLocation() }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
        }
    }

    private func updateSelection(name: String, lat: Double, lon: Double) {
        let point = LocationPoint(name: name, latitude: lat, longitude: lon)
        selectedPoint = point
        latInput = String(format: "%.6f", lat)
        lonInput = String(format: "%.6f", lon)
    }

    private func searchPlace() async {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchQuery
        let search = MKLocalSearch(request: request)
        if let response = try? await search.start(), let item = response.mapItems.first {
            let coord = item.placemark.coordinate
            updateSelection(name: item.name ?? searchQuery, lat: coord.latitude, lon: coord.longitude)
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: coord,
                    span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                )
            )
        }
    }
}
