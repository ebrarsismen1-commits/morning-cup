import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.preferences.hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingFlow()
            }
        }
        .font(.ui(17))
        .lineSpacing(Theme.lineSpacing)
        .foregroundStyle(Palette.coffee)
        .tint(Palette.rose)
        .animation(.default, value: model.preferences.hasCompletedOnboarding)
    }
}

/// Alt menü: yalnızca ana işlevler.
struct MainTabView: View {
    enum Tab: Hashable {
        case today
        case explore
        case saved
        case profile
    }

    @Environment(AppModel.self) private var model
    @State private var selection: Tab = .today

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                TodaysCupView()
            }
            .tabItem { Label("Bugün", systemImage: "house") }
            .tag(Tab.today)

            NavigationStack {
                ExploreView()
            }
            .tabItem { Label("Keşfet", systemImage: "square.grid.2x2") }
            .tag(Tab.explore)

            NavigationStack {
                SavedView { selection = .today }
            }
            .tabItem { Label("Kaydedilenler", systemImage: "bookmark") }
            .tag(Tab.saved)

            NavigationStack {
                ProfileView()
            }
            .tabItem { Label("Profil", systemImage: "person.crop.circle") }
            .tag(Tab.profile)
        }
        .onOpenURL { url in
            selection = .today
            model.handle(url)
        }
        .onChange(of: model.isTodayRequested, initial: true) { _, isRequested in
            guard isRequested else { return }
            selection = .today
            model.isTodayRequested = false
        }
    }
}

#Preview {
    RootView()
        .environment(AppModel())
}
