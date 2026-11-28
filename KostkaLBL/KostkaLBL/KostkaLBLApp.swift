import SwiftUI

@main
struct KostkaLBLApp: App {
    var body: some Scene {
        WindowGroup {
            CubeWebView()
                .ignoresSafeArea()
                .background(Color(red: 0.059, green: 0.067, blue: 0.082).ignoresSafeArea())
                .preferredColorScheme(.dark)
        }
    }
}
