import SwiftUI
import FirebaseCore

/// Root container: hosts the current tab's screen above the shared bottom tab bar.
struct MainView: View {
    @EnvironmentObject private var data: DataManager
    @State private var selectedTab: AppTab = .home

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch selectedTab {
                case .home:
                    HomeView()
                case .budget:
                    BudgetView()
                case .utilities:
                    UtilitiesView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            AppTabBar(selectedTab: $selectedTab)
        }
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {
            // First appearance after sign-in or setup: make sure the screens have data.
            if !data.hasLoaded, let userId = data.userId {
                await data.refreshAll(userId: userId)
            }
        }
    }
}

// MARK: - Tabs

enum AppTab: CaseIterable, Identifiable {
    case home, budget, utilities, settings

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Home"
        case .budget: "Budget"
        case .utilities: "Utilities"
        case .settings: "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .budget: "chart.pie"
        case .utilities: "bolt"
        case .settings: "gearshape"
        }
    }
}

// MARK: - Tab Bar

/// Custom bottom navigation bar with a filled blue pill behind the selected tab.
struct AppTabBar: View {
    @Binding var selectedTab: AppTab

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = tab == selectedTab

                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 18, weight: .semibold))

                        Text(tab.title)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(isSelected ? Theme.white : Theme.darkTextSecondary)
                    .background(
                        isSelected ? Theme.blue : Color.clear,
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .background(Theme.darkSurface.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.darkBorder)
                .frame(height: 1)
        }
    }
}

#Preview {
    if FirebaseApp.app() == nil {
        FirebaseApp.configure()
    }

    return MainView()
        .environmentObject(AuthManager())
        .environmentObject(DataManager())
}
