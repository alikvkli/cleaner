import SwiftUI

@main
struct DevCleanApp: App {
    var body: some Scene {
        WindowGroup {
            MainView()
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1100, height: 720)
    }
}
