import SwiftUI

struct ContentView: View {
    @State private var waypoints: [LocationPoint] = [
        LocationPoint(name: "台北 101", latitude: 25.033964, longitude: 121.564468),
        LocationPoint(name: "國父紀念館", latitude: 25.040161, longitude: 121.560266)
    ]

    var body: some View {
        MapControlView(waypoints: $waypoints)
    }
}
