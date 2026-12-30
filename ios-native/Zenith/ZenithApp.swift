import SwiftData
import SwiftUI

@main
struct ZenithApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(Self.container)
    }

    static var container: ModelContainer = {
        let schema = Schema([
            LedgerEntry.self,
            SplitShare.self,
            Trip.self,
            TripMember.self,
            AppSettings.self,
            CachedFXRate.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("SwiftData container failed: \(error)")
        }
    }()
}
