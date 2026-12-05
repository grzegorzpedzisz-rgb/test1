import SwiftUI

@main
struct iPhoneAgentApp: App {
    @StateObject private var model = AgentViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
        }
    }
}
