import Foundation
import CoreLocation
import Combine
import UIKit

private final class BackgroundLocationKeepAlive: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var isRunning = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
    }

    func start() {
        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestAlwaysAuthorization()
        }
        guard !isRunning else { return }
        isRunning = true
        manager.startUpdatingLocation()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if isRunning && (status == .authorizedAlways || status == .authorizedWhenInUse) {
            manager.startUpdatingLocation()
        }
    }
}

@MainActor
final class LocationSimulationController: ObservableObject {
    @Published var currentSimulatedPoint: LocationPoint?
    @Published var isSimulating: Bool = false
    @Published var isRouteRunning: Bool = false
    @Published var isRandomWalking: Bool = false
    @Published var routeProgress: Double = 0
    @Published var statusMessage: String = "尚未啟動模擬定位"
    @Published var usePreviewEngine: Bool = false
    @Published var enableBreathingSpeed: Bool = true

    private var routeTask: Task<Void, Never>?
    private var teleportKeepAliveTask: Task<Void, Never>?
    private let liveEngine = RemoteXPCLocationEngine()
    private let previewEngine = PreviewSimulationEngine()
    private let backgroundKeepAlive = BackgroundLocationKeepAlive()

    private var activeEngine: LocationSimulationEngine {
        usePreviewEngine ? previewEngine : liveEngine
    }

    func teleport(to point: LocationPoint) async {
        stopRouteOnly()
        do {
            try await activeEngine.setLocation(latitude: point.latitude, longitude: point.longitude)
            currentSimulatedPoint = point
            isSimulating = true
            statusMessage = "已傳送至：\(point.name) (\(point.formattedCoordinates))"
            startTeleportKeepAlive(point: point)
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
        UIApplication.shared.isIdleTimerDisabled = true
        backgroundKeepAlive.start()

        routeTask = Task {
            repeat {
                for index in 0..<(waypoints.count - 1) {
                    if Task.isCancelled { break }
                    let completed = await moveBetween(start: waypoints[index], end: waypoints[index + 1], baseSpeed: speedMetersPerSecond)
                    if !completed { break }
                    routeProgress = Double(index + 1) / Double(waypoints.count - 1)
                }
            } while loop && !Task.isCancelled

            if !Task.isCancelled {
                isRouteRunning = false
                UIApplication.shared.isIdleTimerDisabled = false
                backgroundKeepAlive.stop()
                statusMessage = "路線模擬已完成"
            }
        }
    }

    func startRandomWalk(center: LocationPoint, radiusKm: Double, speedKmh: Double) {
        let clampedRadiusMeters = min(max(radiusKm, 0.05), 20.0) * 1000.0
        let speedMps = min(max(speedKmh, 0.5), 30.0) / 3.6
        stopRouteOnly()
        isRandomWalking = true
        isSimulating = true
        UIApplication.shared.isIdleTimerDisabled = true
        backgroundKeepAlive.start()

        routeTask = Task {
            var current = currentSimulatedPoint ?? center
            while !Task.isCancelled {
                let next = randomPoint(around: center, radiusMeters: clampedRadiusMeters)
                let ok = await moveBetween(start: current, end: next, baseSpeed: speedMps)
                if !ok { break }
                current = next
            }
        }
    }

    // iOS 會還原只送一次的模擬位置，單點傳送需定期重送同座標維持。
    private func startTeleportKeepAlive(point: LocationPoint) {
        teleportKeepAliveTask?.cancel()
        backgroundKeepAlive.start()
        teleportKeepAliveTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 200_000_000)
                if Task.isCancelled { break }
                // 加上幾公尺的微小抖動，避免 iOS 把相同座標視為無變化而還原真實位置。
                let jitterLat = Double.random(in: -0.00003...0.00003)
                let jitterLon = Double.random(in: -0.00003...0.00003)
                try? await activeEngine.setLocation(latitude: point.latitude + jitterLat, longitude: point.longitude + jitterLon)
            }
        }
    }

    func stopRouteOnly() {
        routeTask?.cancel()
        routeTask = nil
        teleportKeepAliveTask?.cancel()
        teleportKeepAliveTask = nil
        isRouteRunning = false
        isRandomWalking = false
        routeProgress = 0
        UIApplication.shared.isIdleTimerDisabled = false
        backgroundKeepAlive.stop()
    }

    private func randomPoint(around center: LocationPoint, radiusMeters: Double) -> LocationPoint {
        let dist = sqrt(Double.random(in: 0.05...1.0)) * radiusMeters
        let angle = Double.random(in: 0...(2.0 * .pi))
        let dLat = (dist * cos(angle)) / 111_320.0
        let cosLat = max(0.1, cos(center.latitude * .pi / 180.0))
        let dLon = (dist * sin(angle)) / (111_320.0 * cosLat)
        return LocationPoint(name: "隨機漫步", latitude: center.latitude + dLat, longitude: center.longitude + dLon)
    }

    @discardableResult
    private func moveBetween(start: LocationPoint, end: LocationPoint, baseSpeed: Double) async -> Bool {
        let locA = CLLocation(latitude: start.latitude, longitude: start.longitude)
        let locB = CLLocation(latitude: end.latitude, longitude: end.longitude)
        let distance = locA.distance(from: locB)
        guard distance > 0.5 else { return true }

        let tickInterval: Double = 0.2
        var traveled: Double = 0
        var consecutiveErrors = 0

        while traveled < distance && !Task.isCancelled {
            let factor = enableBreathingSpeed ? Double.random(in: 0.85...1.15) : 1.0
            traveled = min(distance, traveled + baseSpeed * factor * tickInterval)
            let ratio = traveled / distance

            let lat = start.latitude + (end.latitude - start.latitude) * ratio
            let lon = start.longitude + (end.longitude - start.longitude) * ratio
            let stepPoint = LocationPoint(name: isRandomWalking ? "隨機漫步中" : "路線移動中", latitude: lat, longitude: lon)

            do {
                try await activeEngine.setLocation(latitude: lat, longitude: lon)
                consecutiveErrors = 0
                currentSimulatedPoint = stepPoint
                statusMessage = "\(stepPoint.name)：\(stepPoint.formattedCoordinates)"
            } catch {
                consecutiveErrors += 1
                if consecutiveErrors >= 3 {
                    statusMessage = "移動中斷：\(error.localizedDescription)"
                    stopRouteOnly()
                    return false
                }
            }

            try? await Task.sleep(nanoseconds: UInt64(tickInterval * 1_000_000_000))
        }
        return !Task.isCancelled
    }
}
