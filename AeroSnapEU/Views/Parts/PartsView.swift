import SwiftUI

/// EASA Parts browser. Lists every Part present in the bundled
/// `easa_regulations` table (Part-M / 145 / 66 / 147 / CAMO / CAO / ML /
/// T as of Stage 2 — Part-21 lands in Stage 2.5).
///
/// Stage 2 Phase A: the file is still under `Views/FAR/`; Phase B
/// renames the directory to `Views/Parts/`.
struct PartsView: View {
    @State private var parts: [String] = []
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Group {
                if !loaded {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if parts.isEmpty {
                    ContentUnavailableView(
                        "EASA regulations missing",
                        systemImage: "doc.text.magnifyingglass",
                        description: Text("The bundled SQLite has no Easy Access Rules sections. Rebuild the data pipeline (see HANDOFF.md).")
                    )
                } else {
                    List(parts, id: \.self) { p in
                        NavigationLink(value: p) {
                            HStack {
                                Text(p)
                                    .font(.headline)
                                Spacer()
                                Text(partLabel(p))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(p), \(partLabel(p))")
                            .accessibilityHint("Browse sections in this Part")
                        }
                        .themedRowBackground()
                    }
                    .themedListBackground()
                }
            }
            .navigationTitle("Parts")
            .navigationDestination(for: String.self) { PartView(part: $0) }
            .task {
                self.parts = await EASARepository.shared.allEASAParts()
                self.loaded = true
            }
        }
    }

    /// Short English label for each EASA Part, matching how the
    /// Continuing Airworthiness publication titles them.
    private func partLabel(_ p: String) -> String {
        switch p {
        case "Part-M":    return "Continuing Airworthiness"
        case "Part-ML":   return "Continuing Airworthiness (Light)"
        case "Part-T":    return "Third-Country Aircraft"
        case "Part-145":  return "Maintenance Organisations"
        case "Part-147":  return "Maintenance Training Organisations"
        case "Part-66":   return "Maintenance Licensing"
        case "Part-CAMO": return "Continuing Airworthiness Management Organisations"
        case "Part-CAO":  return "Combined Airworthiness Organisations"
        case "Part-21":   return "Initial Airworthiness (Design + Production)"
        default:          return ""
        }
    }
}

struct PartView: View {
    let part: String
    @State private var sections: [EASARegulation] = []
    @State private var loaded = false

    var body: some View {
        Group {
            if !loaded {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if sections.isEmpty {
                ContentUnavailableView(
                    "No sections",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("\(part) has no sections in the bundled corpus.")
                )
            } else {
                List(sections) { s in
                    NavigationLink(value: s) {
                        RegulationSectionRow(section: s)
                    }
                    .themedRowBackground()
                }
                .themedListBackground()
            }
        }
        .navigationTitle(part)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: EASARegulation.self) { RegulationDetailView(regulationID: $0.id) }
        .task {
            self.sections = await EASARepository.shared.regulationsByPart(part)
            self.loaded = true
        }
    }
}
