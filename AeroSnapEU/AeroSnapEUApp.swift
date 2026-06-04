import SwiftUI
import SwiftData
import UIKit

@main
struct AeroSnapEUApp: App {
    let modelContainer: ModelContainer = Self.makeModelContainer()

    @State private var themeManager = ThemeManager.shared
    @State private var purchaseManager = PurchaseManager.shared

    init() {
        // Same rationale as ICDSnapApp: SwiftUI's interactive dismissal modifier
        // is unreliable when the SearchBar is a sibling of the List rather than
        // inside it. UIScrollView.appearance().keyboardDismissMode is the
        // behavior-only fallback that's safe for List rendering. See
        // ICDSnap/GOTCHAS.md (the canonical writeup).
        UIScrollView.appearance().keyboardDismissMode = .interactive
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(FavoriteManager.shared)
                .environment(RegulationCollectionManager.shared)
                .environment(RegulationNoteManager.shared)
                .environment(AppIconManager.shared)
                .environment(themeManager)
                .environment(purchaseManager)
                .tint(themeManager.tint)
                .preferredColorScheme(themeManager.preferredColorScheme)
                .task {
                    FavoriteManager.shared.setup(context: modelContainer.mainContext)
                    RegulationCollectionManager.shared.setup(context: modelContainer.mainContext)
                    RegulationNoteManager.shared.setup(context: modelContainer.mainContext)
                    await purchaseManager.start()
                }
        }
        .modelContainer(modelContainer)
    }

    private static func makeModelContainer() -> ModelContainer {
        // V2 is the current schema (Phase B.5 — 2026-06-03 rename pass).
        // V1 still ships nested inside `AeroSnapEUSchemaV1` so the
        // migration plan can read pre-B.5 stores and copy rows forward.
        let schema = Schema(versionedSchema: AeroSnapEUSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(
                for: schema,
                migrationPlan: AeroSnapEUMigrationPlan.self,
                configurations: config
            )
        } catch {
            // Migration plan failed — that's a real bug (the plan should
            // cover every shipped → current schema transition). Surface
            // it loudly so it can't slip past testflight.
            fatalError("ModelContainer init failed: \(error)")
        }
    }
}
