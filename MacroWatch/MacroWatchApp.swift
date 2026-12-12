import SwiftUI

@main
struct MacroWatchApp: App {
    @StateObject private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchTodayView()
                .environmentObject(model)
        }
    }
}
