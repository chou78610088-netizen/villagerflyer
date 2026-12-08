import SwiftUI
import MapKit

struct RandomWalkView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var controller: LocationSimulationController
    let center: LocationPoint

    @State private var radiusText: String = "0.5"
    @State private var speedText: String = "5"
    @State private var cameraPosition: MapCameraPosition

    private let radiusPresets: [Double] = [0.25, 0.5, 1, 2]

    init(center: LocationPoint) {
        self.center = center
        _cameraPosition = State(initialValue: .region(
            MKCoordinateRegion(
                center: center.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
            )
        ))
    }

    private var radiusKm: Double {
        min(max(Double(radiusText) ?? 0.5, 0.05), 20.0)
    }

    private var speedKmh: Double {
        min(max(Double(speedText) ?? 5.0, 0.5), 30.0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ZStack(alignment: .topLeading) {
                        Map(position: $cameraPosition) {
                            MapCircle(center: center.coordinate, radius: radiusKm * 1000)
                                .foregroundStyle(.cyan.opacity(0.18))
                                .stroke(.cyan.opacity(0.8), lineWidth: 2)

                            Annotation("", coordinate: center.coordinate) {
                                ZStack {
                                    Circle()
                                        .fill(.blue)
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().stroke(.white, lineWidth: 2.5))
                                    Image(systemName: "figure.walk")
                                        .foregroundStyle(.white)
                                        .font(.system(size: 16, weight: .bold))
                                }
                            }
                        }
                        .frame(height: 210)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                        Label("隨機漫步", systemImage: "location.north.circle.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(10)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Label("半徑（公里）", systemImage: "circle.dashed")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)

                        HStack {
                            TextField("0.5", text: $radiusText)
                                .font(.title.bold())
                                .keyboardType(.decimalPad)
                            Text("km")
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                            ForEach(radiusPresets, id: \.self) { preset in
                                let isSelected = abs(radiusKm - preset) < 0.001
                                Button {
                                    radiusText = preset == floor(preset) ? "\(Int(preset))" : "\(preset)"
                                    let delta = max(0.008, preset * 0.025)
                                    cameraPosition = .region(MKCoordinateRegion(
                                        center: center.coordinate,
                                        span: MKCoordinateSpan(latitudeDelta: delta, longitudeDelta: delta)
                                    ))
                                } label: {
                                    Text("\(preset == floor(preset) ? "\(Int(preset))" : "\(preset)") km")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(isSelected ? .cyan : .primary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(isSelected ? Color.blue.opacity(0.25) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }

                        Text("0.05–20 km")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18))

                    VStack(alignment: .leading, spacing: 12) {
                        Label("速度（公里 / 小時）", systemImage: "speedometer")
                            .font(.subheadline.weight(.semibold))

                        HStack {
                            TextField("5", text: $speedText)
                                .font(.title.bold())
                                .keyboardType(.decimalPad)
                            Text("km/h")
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))

                        Text("0.5–30 km/h")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18))
                }
                .padding()
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    controller.startRandomWalk(center: center, radiusKm: radiusKm, speedKmh: speedKmh)
                    dismiss()
                } label: {
                    Label("開始隨機漫步", systemImage: "figure.walk.motion")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing), in: Capsule())
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("隨機漫步")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
