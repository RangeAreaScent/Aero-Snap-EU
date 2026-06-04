import SwiftUI

/// 5-tab IA decided 2026-05-31, mirrors Aero Snap (US/FAA) sibling.
/// Series shell standard is 4 tabs (Search/Favorites/Collections/Settings);
/// Aero (EU) adds **one domain extension** — `Parts` — for the EASA Easy
/// Access Rules (Part-M / Part-145 / Part-66 / Part-147 / Part-CAMO /
/// Part-CAO / Part-ML / Part-21) browser, which line maintenance staff
/// open often enough to deserve its own tab. TCDS (Aircraft) collapses
/// into Search as a 6th search mode + browse state; My Aircraft
/// (tail-number folders) collapses into Collections.
///
/// **EASA Airworthiness Directives are NOT bundled** (per G04 spec §2-6
/// + §13). EASA ADs are issued bi-weekly; quarterly bundle cadence
/// would risk missed compliance. App points users to ad.easa.europa.eu
/// for real-time AD subscription.
struct ContentView: View {
    @State private var selection: AppTab = .search
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding: Bool = false

    var body: some View {
        TabView(selection: $selection) {
            Tab("Search", systemImage: "magnifyingglass", value: AppTab.search) {
                SearchView()
            }
            Tab("Parts", systemImage: "doc.text", value: AppTab.far) {
                PartsView()
            }
            Tab("Favorites", systemImage: "star.fill", value: AppTab.favorites) {
                FavoritesView()
            }
            Tab("Collections", systemImage: "folder.fill", value: AppTab.collections) {
                CollectionsView()
            }
            Tab("Settings", systemImage: "gearshape.fill", value: AppTab.settings) {
                SettingsView()
            }
        }
        .onChange(of: selection) { _, _ in
            Haptics.impact(.light)
        }
        .fullScreenCover(isPresented: Binding(
            get: { !hasSeenOnboarding },
            set: { hasSeenOnboarding = !$0 }
        )) {
            OnboardingView()
        }
    }
}

enum AppTab: Hashable {
    case search
    case far
    case favorites
    case collections
    case settings
}
