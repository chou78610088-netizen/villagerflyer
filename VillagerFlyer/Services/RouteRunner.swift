import Foundation
import CoreLocation
import Combine

@MainActor
final class LocationSimulationController: ObservableObject {
    @Published var currentSimulatedPoint: LocationPoint?
    @Published var isSimulating: Bool = false
    @Published var isRouteRunning: Bool = false
    @Published var routeProgress: Double = 0
    @Published var statusMessage: String = "尚未啟動模擬定位"
    @Published var usePreviewEngine: Bool = true
    @Published var enableBreathingSpeed: Bool = true

    private var routeTask: Task<Void, Never>?

    private var activeEngine: LocationSimulationEngine {
        usePreviewEngine ? PreviewSimulationEngine() : RemoteXPCLocationEngine()
    }

    func teleport(to point: LocationPoint) async {
        stopRouteOnly()
        do {
            try await activeEngine.setLocation(latitude: point.latitude, longitude: point.longitude)
            currentSimulatedPoint = point
            isSimulating = true
            statusMessage = "已傳送至：\(point.name) (\(point.formattedCoordinates))"
        } catch {
            statusMessage = "傳送失敗：\(error.localizedDescription)"
        }
    }

    func restoreRealLocation() async {
        stopRouteOnly()
        do {
            try await activeEngine.clearSimulatedLocation()
            currentSimulatedPoint = nil
            isSimulating = false
            statusMessage = "已清除模擬定位，恢復真實位置"
        } catch {
            statusMessage = "恢復失敗：\(error.localizedDescription)"
        }
    }

    func startRoute(waypoints: [LocationPoint], speedMetersPerSecond: Double, loop: Bool) {
        guard waypoints.count >= 2 else {
            statusMessage = "路線至少需要 2 個路點"
            return
        }
        stopRouteOnly()
        isRouteRunning = true
        isSimulating = true

        routeTask = Task {
            repeat {
                for index in 0..<(waypoints.count - 1) {
                    if Task.isCancelled { break }
                    let start = waypoints[index]
                    let end = waypoints[index + 1]
                    await moveBetween(start: start, end: end, baseSpeed: speedMetersPerSecond)
                    routeProgress = Double(index + 1) / Double(waypoints.count - 1)
                }
            } while loop && !Task.isCancelled

            if !Task.isCancelled {
                isRouteRunning = false
                statusMessage = "路線模擬已完成"
            }
        }
    }

    func stopRouteOnly() {
        routeTask?.cancel()
        routeTask = nil
        isRouteRunning = false
        routeProgress = 0
    }

    private func moveBetween(start: LocationPoint, end: LocationPoint, baseSpeed: Double) async {
        let locA = CLLocation(latitude: start.latitude, longitude: start.longitude)
        let locB = CLLocation(latitude: end.latitude, longitude: end.longitude)
        let distance = locA.distance(from: locB)
        guard distance > 0.5 else { return }

        let tickInterval: Double = 1.0
        var traveled: Double = 0

        while traveled < distance && !Task.isCancelled {
            let speedFactor = enableBreathingSpeed ? Double.random(in: 0.85...1.15) : 1.0
            traveled = min(distance, traveled + baseSpeed * speedFactor * tickInterval)
            let ratio = traveled / distance

            let lat = start.latitude + (end.latitude - start.latitude) * ratio
            let lon = start.longitude + (end.longitude - start.longitude) * ratio
            let stepPoint = LocationPoint(name: "路線移動中", latitude: lat, longitude: lon)

            do {
                try await activeEngine.setLocation(latitude: lat, longitude: lon)
                currentSimulatedPoint = stepPoint
                statusMessage = "移動中：\(stepPoint.formattedCoordinates)"
            } catch {
                statusMessage = "路線中斷：\(error.localizedDescription)"
                stopRouteOnly()
                return
            }

            try? await Task.sleep(nanoseconds: UInt64(tickInterval * 1_000_000_000))
        }
    }
}
