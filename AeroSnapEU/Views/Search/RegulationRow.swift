import SwiftUI

/// Row for an EASA regulation in the Search results list.
///
/// Stage 2 Phase A: the type `EASARegulation` now holds an EASA regulation
/// summary (section_id, part_code, heading, citation, last_amended).
/// Phase B will rename RegulationRow → RegulationRow and EASARegulation →
/// EASARegulation.
struct RegulationRow: View {
    let summary: EASARegulation
    @AppStorage("copyFormat") private var copyFormatRaw: String = CopyFormat.withTitle.rawValue
    private var copyFormat: CopyFormat {
        CopyFormat(rawValue: copyFormatRaw) ?? .withTitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(summary.sectionId)
                    .font(.headline.monospaced())
                Text(summary.partCode)
                    .font(.caption2.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(Capsule())
                Spacer()
                if let date = summary.lastAmended {
                    Text(date)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            Text(summary.heading)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11yLabel)
        .accessibilityHint("Opens the regulation detail view")
        // Swipe-from-leading for one-tap copy in the user's default format.
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                let t = AeroCopier.copy(summary, format: copyFormat)
                CopyToast.shared.show(t)
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .tint(.blue)
        }
        .contextMenu {
            Button {
                let t = AeroCopier.copy(summary, format: .short)
                CopyToast.shared.show(t)
            } label: { Label("Copy citation", systemImage: "text.alignleft") }
            Button {
                let t = AeroCopier.copy(summary, format: .withTitle)
                CopyToast.shared.show(t)
            } label: { Label("Copy citation + heading", systemImage: "text.line.first.and.arrowtriangle.forward") }
        }
    }

    private var a11yLabel: String {
        var parts: [String] = [summary.citation, summary.heading]
        if let date = summary.lastAmended { parts.append("last amended \(date)") }
        return parts.joined(separator: ", ")
    }
}

/// Row for the Parts-browser list. Same shape as RegulationRow but a different
/// struct (EASARegulation placeholder) until Phase B consolidates them.
struct RegulationSectionRow: View {
    let section: EASARegulation
    @AppStorage("copyFormat") private var copyFormatRaw: String = CopyFormat.withTitle.rawValue
    @AppStorage("bluebookCitation") private var bluebookCitation: Bool = false
    private var copyFormat: CopyFormat {
        CopyFormat(rawValue: copyFormatRaw) ?? .withTitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(displayCitation)
                .font(.headline.monospaced())
            Text(section.heading)
                .font(.subheadline)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(displayCitation), \(section.heading)")
        .accessibilityHint("Opens the section text")
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                let t = AeroCopier.copy(section, format: copyFormat, bluebook: bluebookCitation)
                CopyToast.shared.show(t)
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .tint(.blue)
        }
        .contextMenu {
            Button {
                let t = AeroCopier.copy(section, format: .short, bluebook: bluebookCitation)
                CopyToast.shared.show(t)
            } label: { Label("Copy citation", systemImage: "text.alignleft") }
            Button {
                let t = AeroCopier.copy(section, format: .withTitle, bluebook: bluebookCitation)
                CopyToast.shared.show(t)
            } label: { Label("Copy citation + heading", systemImage: "text.line.first.and.arrowtriangle.forward") }
        }
    }

    private var displayCitation: String {
        bluebookCitation ? AeroCopier.bluebookCitation(section) : section.citation
    }
}
