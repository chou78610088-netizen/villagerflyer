import SwiftUI

struct ContentView: View {
    @State private var waypoints: [LocationPoint] = [
        LocationPoint(name: "台北 101", latitude: 25.033964, longitude: 121.564468),
        LocationPoint(name: "國父紀念館", latitude: 25.040161, longitude: 121.560266)
    ]

    var body: some View {
        TabView {
            MapControlView(waypoints: $waypoints)
                .tabItem {
                    Label("地圖定位", systemImage: "map.fill")
                }

            RouteBuilderView(waypoints: $waypoints)
                .tabItem {
                    Label("路線模擬", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                }

            PairingSettingsView()
                .tabItem {
                    Label("設定與配對", systemImage: "gearshape.fill")
                }
        }
    }
}
