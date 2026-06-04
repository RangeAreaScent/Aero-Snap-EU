import SwiftUI
import SwiftData

/// Detail view for an EASA regulation. Renders the IR body, plus inline
/// AMC and GM sections (mirrors EASA's own Easy Access Rules layout).
///
/// Stage 2 Phase A: the type name is still `RegulationDetailView` to minimise
/// churn; Phase B renames to `RegulationDetailView`. The `regulationID`
/// parameter now carries the EASA regulation row id (e.g.
/// `part-145-145-a-50`), and the SwiftData stores (Favorite / Note /
/// Collection item) key on that id under their existing `regulationID`
/// column.
struct RegulationDetailView: View {
    let regulationID: String   // == regulation row id, e.g. "part-145-145-a-50"

    @Environment(FavoriteManager.self) private var favorites
    @Environment(RegulationCollectionManager.self) private var collectionManager
    @Environment(RegulationNoteManager.self) private var notes
    @Query(filter: #Predicate<RegulationCollection> { $0.kindRaw == "folder" },
           sort: \RegulationCollection.name) private var folders: [RegulationCollection]
    @Query private var allNotes: [RegulationNote]

    @AppStorage("copyFormat") private var copyFormatRaw: String = CopyFormat.withTitle.rawValue
    private var defaultCopyFormat: CopyFormat {
        CopyFormat(rawValue: copyFormatRaw) ?? .withTitle
    }

    @State private var detail: EASARegulationDetail?
    @State private var loaded = false
    @State private var showNoteEditor = false

    private var currentNote: RegulationNote? {
        allNotes.first { $0.regulationID == regulationID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let d = detail {
                    header(d)
                    if !d.body.isEmpty {
                        sectionDivider("Regulation")
                        Text(d.body)
                            .font(.callout)
                            .textSelection(.enabled)
                    }
                    if let amc = d.amcText, !amc.isEmpty {
                        sectionDivider("AMC — Acceptable Means of Compliance")
                        Text(amc)
                            .font(.callout)
                            .textSelection(.enabled)
                    }
                    if let gm = d.gmText, !gm.isEmpty {
                        sectionDivider("GM — Guidance Material")
                        Text(gm)
                            .font(.callout)
                            .textSelection(.enabled)
                    }

                    sectionDivider("Notes")
                    noteSection

                    sectionDivider("Source")
                    sourceLinks(d)
                } else if loaded {
                    ContentUnavailableView("Regulation not found",
                                           systemImage: "questionmark.circle")
                } else {
                    ProgressView()
                }
            }
            .padding()
        }
        .navigationTitle(detail?.summary.sectionId ?? "Regulation")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(CopyToastOverlay(), alignment: .top)
        .sheet(isPresented: $showNoteEditor) {
            NoteEditorSheet(
                regulationID: regulationID,
                initialBody: currentNote?.body ?? "",
                onSave: { newBody in
                    notes.save(regulationID: regulationID, body: newBody)
                    Haptics.notification(.success)
                },
                onDelete: currentNote == nil ? nil : {
                    notes.delete(regulationID: regulationID)
                    Haptics.impact(.medium)
                }
            )
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let isFav = favorites.isFavorite(regulationID: regulationID)
                Button {
                    favorites.toggle(regulationID: regulationID)
                    Haptics.impact(.light)
                } label: {
                    Image(systemName: isFav ? "star.fill" : "star")
                }
                .accessibilityLabel(isFav ? "Remove from Favorites" : "Add to Favorites")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if folders.isEmpty {
                        Text("No folders yet. Create one in Collections.")
                    } else {
                        ForEach(folders) { folder in
                            Button {
                                collectionManager.addItem(regulationID, to: folder)
                                Haptics.notification(.success)
                            } label: {
                                Label(folder.name, systemImage: "folder")
                            }
                        }
                    }
                } label: {
                    Image(systemName: "folder.badge.plus")
                        .accessibilityLabel("Add to folder")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                copyMenu
            }
        }
        .task { await load() }
    }

    @ViewBuilder
    private var copyMenu: some View {
        Menu {
            if let s = detail?.summary {
                Button {
                    let text = AeroCopier.copy(s, format: .short)
                    CopyToast.shared.show(text)
                } label: { Label("Citation", systemImage: "text.alignleft") }

                Button {
                    let text = AeroCopier.copy(s, format: .withTitle)
                    CopyToast.shared.show(text)
                } label: { Label("Citation + heading", systemImage: "text.line.first.and.arrowtriangle.forward") }

                if let d = detail {
                    Button {
                        let text = AeroCopier.copyFullDetail(d)
                        CopyToast.shared.show(String(text.split(separator: "\n").first ?? ""))
                    } label: { Label("Full detail (rule + AMC + GM)", systemImage: "doc.text") }
                }
            }
        } label: {
            Image(systemName: "doc.on.doc")
                .accessibilityLabel("Copy")
        }
    }

    @ViewBuilder
    private func header(_ d: EASARegulationDetail) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(d.summary.heading)
                .font(.title3.bold())
            HStack(spacing: 12) {
                Label(d.summary.citation, systemImage: "doc.text")
                if let date = d.summary.lastAmended {
                    Label("Last amended " + date, systemImage: "calendar")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if !d.regulationRoot.isEmpty {
                Label("Authority: \(d.regulationRoot)", systemImage: "building.columns")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    @ViewBuilder
    private func sourceLinks(_ d: EASARegulationDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Easy Access Rules for Continuing Airworthiness",
                  systemImage: "book.closed")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let url = URL(string: "https://www.easa.europa.eu/en/document-library/easy-access-rules/easy-access-rules-continuing-airworthiness") {
                Link("Open on EASA Document Library", destination: url)
                    .font(.caption.bold())
            }
        }
    }

    @ViewBuilder
    private var noteSection: some View {
        if let note = currentNote {
            Button {
                showNoteEditor = true
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(note.body)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Updated \(note.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.yellow.opacity(0.35), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)
        } else {
            Button {
                showNoteEditor = true
            } label: {
                Label("Add a note", systemImage: "square.and.pencil")
                    .font(.callout)
                    .foregroundStyle(.tint)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func sectionDivider(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption.bold().smallCaps())
            .foregroundStyle(.secondary)
            .padding(.top, 8)
    }

    private func load() async {
        let d = await EASARepository.shared.regulation(byID: regulationID)
        self.detail = d
        self.loaded = true
    }
}

