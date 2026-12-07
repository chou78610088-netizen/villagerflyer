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

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    TextField("搜尋地點或地址...", text: $searchQuery)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { Task { await searchPlace() } }
                    Button("搜尋") {
                        Task { await searchPlace() }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal)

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
                    .onTapGesture { screenCoord in
                        if let coord = proxy.convert(screenCoord, from: .local) {
                            updateSelection(name: "地圖選點", lat: coord.latitude, lon: coord.longitude)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)

                VStack(spacing: 8) {
                    HStack {
                        TextField("緯度", text: $latInput)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.decimalPad)
                        TextField("經度", text: $lonInput)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.decimalPad)
                        Button("套用座標") {
                            if let lat = Double(latInput), let lon = Double(lonInput) {
                                updateSelection(name: "手動座標", lat: lat, lon: lon)
                            }
                        }
                        .buttonStyle(.bordered)
                    }

                    Text(controller.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 10) {
                        Button("傳送至此位置") {
                            guard let point = selectedPoint else { return }
                            Task { await controller.teleport(to: point) }
                        }
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)

                        Button("加入路線") {
                            if let point = selectedPoint {
                                waypoints.append(point)
                            }
                        }
                        .buttonStyle(.bordered)

                        Button("恢復真實位置", role: .destructive) {
                            Task { await controller.restoreRealLocation() }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding()
                .background(.ultraThinMaterial)
            }
            .navigationTitle("村民飛行器")
            .navigationBarTitleDisplayMode(.inline)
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
