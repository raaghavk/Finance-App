import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settings: [AppSettings]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]

    @State private var tab: AppTab = .home

    private var current: AppSettings? { settings.first }

    var body: some View {
        Group {
            if current?.onboardingComplete == true {
                TabView(selection: $tab) {
                    HomeView(tab: $tab)
                        .tabItem { Label("Home", systemImage: "house.fill") }
                        .tag(AppTab.home)
                    TripListView()
                        .tabItem { Label("Trips", systemImage: "airplane") }
                        .tag(AppTab.trips)
                    LedgerView()
                        .tabItem { Label("Activity", systemImage: "list.bullet.rectangle") }
                        .tag(AppTab.activity)
                }
                .tint(.accentColor)
            } else {
                OnboardingView()
            }
        }
        .onAppear {
            if settings.isEmpty {
                modelContext.insert(AppSettings())
                try? modelContext.save()
            }
            LedgerMath.publishWidget(settings: current, entries: entries)
        }
        .onChange(of: entries.count) { _, _ in
            LedgerMath.publishWidget(settings: current, entries: entries)
        }
    }
}

enum AppTab: Hashable {
    case home, trips, activity
}
