import SwiftUI
import SwiftData

struct FavoritesView: View {
    @Environment(FavoriteManager.self) private var favorites
    @State private var regulations: [EASARegulation] = []

    var body: some View {
        NavigationStack {
            Group {
                if regulations.isEmpty {
                    ContentUnavailableView(
                        "No favorites yet",
                        systemImage: "star",
                        description: Text("Tap the star on any EASA regulation to save it here.")
                    )
                } else {
                    List(regulations) { s in
                        NavigationLink(value: SearchHit.regulation(s)) {
                            RegulationRow(summary: s)
                        }
                        .themedRowBackground()
                    }
                    .themedListBackground()
                }
            }
            .navigationTitle("Favorites")
            .toolbar {
                if !regulations.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            ShareLink(
                                item: Exporter.tempFile(
                                    named: "aero-snap-eu-favorites.csv",
                                    content: Exporter.csv(favoriteRegulations: regulations)
                                ),
                                preview: SharePreview("Favorites (CSV)",
                                                      image: Image(systemName: "tablecells"))
                            ) {
                                Label("Export as CSV", systemImage: "tablecells")
                            }
                            ShareLink(
                                item: Exporter.tempFile(
                                    named: "aero-snap-eu-favorites.pdf",
                                    data: Exporter.pdf(
                                        title: "Aero Snap (EU) — Favorites",
                                        plainText: Exporter.plainText(favoriteRegulations: regulations)
                                    )
                                ),
                                preview: SharePreview("Favorites (PDF)",
                                                      image: Image(systemName: "doc.richtext"))
                            ) {
                                Label("Export as PDF", systemImage: "doc.richtext")
                            }
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationDestination(for: SearchHit.self) { hit in
                switch hit {
                case .regulation(let s): RegulationDetailView(regulationID: s.id)
                case .tcds(let t):       TCDSDetailView(tcds: t)
                case .topic(let t):      TopicDetailView(topic: t)
                }
            }
            .task { await refresh() }
        }
    }

    private func refresh() async {
        let ids = favorites.allFavoriteRegulationIDs()
        var out: [EASARegulation] = []
        for id in ids {
            if let d = await EASARepository.shared.regulation(byID: id) {
                out.append(d.summary)
            }
        }
        self.regulations = out
    }
}
