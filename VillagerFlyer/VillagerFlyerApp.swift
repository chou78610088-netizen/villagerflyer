import SwiftUI

@main
struct VillagerFlyerApp: App {
    @StateObject private var simulationController = LocationSimulationController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(simulationController)
        }
    }
}
