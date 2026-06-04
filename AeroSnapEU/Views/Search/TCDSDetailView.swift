import SwiftUI

/// TCDS detail screen — navigation destination from Search → TCDS row.
///
/// Stage 2 Phase A: the US sibling's "View applicable ADs" cross-link
/// is removed. EASA equivalents would be "Easy Access Rules referencing
/// this type" — deferred to Stage 2.5 once Part-21 (Initial Airworthiness)
/// is bundled.
struct TCDSDetailView: View {
    let tcds: TCDSummary

    /// Decode the `specifications` JSON blob into ordered key/value pairs.
    /// Returns an empty array on parse failure.
    private var specs: [(label: String, value: String)] {
        guard let data = tcds.specifications.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data),
              let dict = raw as? [String: Any]
        else {
            return []
        }
        let preferredOrder = [
            "common_name", "family",
            "engine", "engine_options",
            "category", "notable",
            "seats", "mtow_lbs",
        ]
        let prettyLabel: [String: String] = [
            "common_name":    "Common name",
            "family":         "Family",
            "engine":         "Engine",
            "engine_options": "Engine options",
            "category":       "Airworthiness category",
            "notable":        "Notable",
            "seats":          "Seats",
            "mtow_lbs":       "MTOW (lbs)",
        ]
        var ordered: [(String, String)] = []
        var seen = Set<String>()
        for key in preferredOrder {
            if let value = dict[key] {
                ordered.append((prettyLabel[key] ?? key, "\(value)"))
                seen.insert(key)
            }
        }
        for key in dict.keys.sorted() where !seen.contains(key) {
            ordered.append((key.replacingOccurrences(of: "_", with: " ").capitalized,
                            "\(dict[key]!)"))
        }
        return ordered
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(tcds.manufacturer).font(.title3.bold())
                Text("TCDS \(tcds.tcdsNumber) · \(tcds.category)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                if let d = tcds.issueDate {
                    Text("Issued " + d)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Divider()
                Text("Models").font(.caption.bold().smallCaps())
                    .foregroundStyle(.secondary)
                Text(tcds.models)
                    .font(.callout)
                    .textSelection(.enabled)

                if !specs.isEmpty {
                    Divider()
                    Text("Specifications").font(.caption.bold().smallCaps())
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(specs, id: \.label) { row in
                            HStack(alignment: .firstTextBaseline) {
                                Text(row.label)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 130, alignment: .leading)
                                Text(row.value)
                                    .font(.caption)
                                    .textSelection(.enabled)
                                Spacer()
                            }
                        }
                    }
                }

                if let url = tcds.pdfURL {
                    Divider()
                    Link(destination: url) {
                        Label("Open TCDS PDF on EASA", systemImage: "safari")
                    }
                }
            }
            .padding()
        }
        .navigationTitle(tcds.tcdsNumber)
        .navigationBarTitleDisplayMode(.inline)
        .overlay(CopyToastOverlay(), alignment: .top)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        let t = AeroCopier.copy(tcds, format: .short)
                        CopyToast.shared.show(t)
                    } label: { Label("TCDS number", systemImage: "number") }
                    Button {
                        let t = AeroCopier.copy(tcds, format: .withTitle)
                        CopyToast.shared.show(t)
                    } label: { Label("TCDS + manufacturer", systemImage: "text.line.first.and.arrowtriangle.forward") }
                    Button {
                        let t = AeroCopier.copyFullDetail(tcds)
                        CopyToast.shared.show(String(t.split(separator: "\n").first ?? ""))
                    } label: { Label("Full detail", systemImage: "doc.text") }
                } label: {
                    Image(systemName: "doc.on.doc")
                }
            }
        }
    }
}
