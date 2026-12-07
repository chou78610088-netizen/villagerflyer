import SwiftUI

@main
struct VillagerFlyerApp: App {
    @StateObject private var simulationController = LocationSimulationController()
    @StateObject private var tunnelManager = LocalTunnelManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(simulationController)
                .environmentObject(tunnelManager)
        }
    }
}
