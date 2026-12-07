import SwiftUI

struct RouteBuilderView: View {
    @EnvironmentObject private var controller: LocationSimulationController
    @Binding var waypoints: [LocationPoint]

    @State private var selectedSpeed: MovementSpeedPreset = .walk
    @State private var loopRoute: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section("模擬移動控制") {
                    Picker("移動速度", selection: $selectedSpeed) {
                        ForEach(MovementSpeedPreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }

                    Toggle("呼吸變速（隨機 ±15% 微調）", isOn: $controller.enableBreathingSpeed)
                    Toggle("循環播放路線", isOn: $loopRoute)

                    if controller.isRouteRunning {
                        ProgressView(value: controller.routeProgress)
                        Button("停止路線模擬", role: .destructive) {
                            controller.stopRouteOnly()
                        }
                    } else {
                        Button("開始路線模擬") {
                            controller.startRoute(
                                waypoints: waypoints,
                                speedMetersPerSecond: selectedSpeed.metersPerSecond,
                                loop: loopRoute
                            )
                        }
                        .disabled(waypoints.count < 2)
                    }
                }

                Section("路點清單 (\(waypoints.count))") {
                    ForEach(waypoints) { point in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(point.name)
                                .font(.headline)
                            Text(point.formattedCoordinates)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        waypoints.remove(atOffsets: offsets)
                    }
                    .onMove { source, destination in
                        waypoints.move(fromOffsets: source, toOffset: destination)
                    }
                }
            }
            .navigationTitle("路線模擬")
            .toolbar {
                EditButton()
            }
        }
    }
}
