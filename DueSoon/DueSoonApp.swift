import SwiftUI
import BackgroundTasks

@main
struct DueSoonApp: App {
    @State private var store = DueStore.shared
    @State private var entitlements = EntitlementManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(entitlements)
                .tint(Palette.brand)
                .task { await entitlements.start(store: store) }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: Task { await store.refreshAll() }
            case .background: BackgroundRefresh.schedule()
            default: break
            }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            BackgroundRefresh.schedule()
            await DueStore.shared.refreshAll()
        }
    }
}

enum BackgroundRefresh {
    static let identifier = "com.duesoon.refresh"

    /// Ask iOS to wake us roughly every couple of hours to re-pull feeds and re-plan reminders.
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 2 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}

struct RootView: View {
    @Environment(DueStore.self) private var store

    var body: some View {
        if store.state.onboarded {
            MainTabView()
        } else {
            OnboardingView()
        }
    }
}

struct MainTabView: View {
    @State private var tab: String = {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count { return args[i + 1] }
        return "upnext"
    }()

    var body: some View {
        TabView(selection: $tab) {
            UpNextView()
                .tabItem { Label("Up Next", systemImage: "checklist") }
                .tag("upnext")
            CoursesView()
                .tabItem { Label("Courses", systemImage: "books.vertical") }
                .tag("courses")
            GradeToolsView()
                .tabItem { Label("Grades", systemImage: "function") }
                .tag("grades")
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag("settings")
        }
    }
}
