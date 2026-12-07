import Foundation
import CoreLocation

struct LocationPoint: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var latitude: Double
    var longitude: Double

    init(id: UUID = UUID(), name: String = "自訂地點", latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var formattedCoordinates: String {
        String(format: "%.6f, %.6f", latitude, longitude)
    }
}

enum MovementSpeedPreset: String, CaseIterable, Identifiable {
    case walk = "步行 (1.4 m/s)"
    case bike = "騎車 (4.5 m/s)"
    case drive = "開車 (13.9 m/s)"

    var id: String { rawValue }

    var metersPerSecond: Double {
        switch self {
        case .walk: return 1.4
        case .bike: return 4.5
        case .drive: return 13.9
        }
    }
}
