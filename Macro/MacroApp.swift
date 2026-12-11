import SwiftUI

@main
struct MacroApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Palette.green)
        }
    }
}

struct RootView: View {
    @State private var tab: Tab = .today

    enum Tab: Hashable {
        case today, trends, settings
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "fork.knife") }
                .tag(Tab.today)

            TrendsView()
                .tabItem { Label("Progress", systemImage: "chart.xyaxis.line") }
                .tag(Tab.trends)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
                .tag(Tab.settings)
        }
        .toolbarBackground(Palette.paper, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}
