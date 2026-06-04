import SwiftUI
import SwiftData

/// Collections — two kinds:
///   • **Aircraft**: a tail-number-keyed grouping. In the EU sibling the
///     auto-match-by-model feature is disabled (no manufacturer/model
///     columns in the EASA regulations table); the user adds regulations
///     manually, same as a folder. Stage 2.5 may repurpose this for
///     "operator-specific fleet rulesets" instead.
///   • **Folder**: generic grouping, manually added items.
///
/// Stage 2 Phase A: the SwiftData model names (RegulationCollection /
/// RegulationCollectionItem) and the manager (RegulationCollectionManager)
/// are kept as Stage 1 placeholders; Phase B renames to
/// RegulationCollection / RegulationCollectionItem.
struct CollectionsView: View {
    @Environment(RegulationCollectionManager.self) private var manager
    @Query(sort: \RegulationCollection.name) private var collections: [RegulationCollection]
    @State private var showingNew = false

    var body: some View {
        NavigationStack {
            Group {
                if collections.isEmpty {
                    ContentUnavailableView(
                        "No collections yet",
                        systemImage: "folder.badge.plus",
                        description: Text("Tap + to create a folder of EASA regulations — e.g. a Part-145 audit checklist or a 100-hour inspection ruleset.")
                    )
                } else {
                    List(collections) { c in
                        NavigationLink(value: c) {
                            collectionRow(c)
                        }
                        .themedRowBackground()
                    }
                    .themedListBackground()
                }
            }
            .navigationTitle("Collections")
            .navigationDestination(for: RegulationCollection.self) {
                RegulationCollectionDetail(collection: $0)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingNew = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNew) {
                NewCollectionSheet(isPresented: $showingNew)
            }
        }
    }

    @ViewBuilder
    private func collectionRow(_ c: RegulationCollection) -> some View {
        HStack(spacing: 12) {
            CollectionIcon(raw: c.icon, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.name).font(.headline)
                Text("\(c.items.count) regulation\(c.items.count == 1 ? "" : "s")")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Create sheet

private struct NewCollectionSheet: View {
    @Environment(RegulationCollectionManager.self) private var manager
    @Binding var isPresented: Bool

    @State private var kind: CollectionKind = .folder
    @State private var name = ""
    @State private var notes = ""
    @State private var icon: String = CollectionKind.folder.defaultIcon

    var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(CollectionKind.allCases, id: \.self) { k in
                            Label(k.displayName, systemImage: k.iconName).tag(k)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { old, new in
                        if icon == old.defaultIcon { icon = new.defaultIcon }
                    }
                } footer: {
                    Text(kindFooter).font(.caption)
                }

                Section(kind == .aircraft ? "Aircraft" : "Folder") {
                    TextField(namePlaceholder, text: $name)
                        .textInputAutocapitalization(kind == .aircraft ? .characters : .sentences)
                        .autocorrectionDisabled(kind == .aircraft)
                    if kind == .folder {
                        TextField("Notes (optional)", text: $notes, axis: .vertical)
                            .lineLimit(2...4)
                    }
                }

                Section("Icon") {
                    HStack(spacing: 12) {
                        CollectionIcon(raw: icon, size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(trimmedName.isEmpty ? namePlaceholder : trimmedName)
                                .font(.headline)
                                .foregroundStyle(trimmedName.isEmpty ? .secondary : .primary)
                            Text(kind.displayName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    CollectionIconPicker(selection: $icon)
                }
            }
            .navigationTitle("New Collection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { isPresented = false }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") { create() }
                        .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var namePlaceholder: String {
        switch kind {
        case .aircraft: return "Tail number (e.g. D-AIBL)"
        case .folder:   return "Folder name (e.g. Part-145 audit checklist)"
        }
    }

    private var kindFooter: String {
        switch kind {
        case .aircraft:
            return "A tail-number-keyed grouping. Add EASA regulations manually from the regulation detail screen."
        case .folder:
            return "A generic grouping. Add EASA regulations manually from the regulation detail screen."
        }
    }

    private func create() {
        let n = notes.trimmingCharacters(in: .whitespaces)
        manager.create(
            name: trimmedName,
            kind: kind,
            icon: icon,
            model: nil,
            notes: kind == .folder && !n.isEmpty ? n : nil
        )
        isPresented = false
    }
}

// MARK: - Collection detail

struct RegulationCollectionDetail: View {
    let collection: RegulationCollection
    @Environment(RegulationCollectionManager.self) private var manager

    var body: some View {
        FolderDetailBody(collection: collection)
            .navigationTitle(collection.name)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SearchHit.self) { hit in
                switch hit {
                case .regulation(let s): RegulationDetailView(regulationID: s.id)
                case .tcds(let t):       TCDSDetailView(tcds: t)
                case .topic(let t):      TopicDetailView(topic: t)
                }
            }
    }
}

private struct FolderDetailBody: View {
    let collection: RegulationCollection
    @Environment(RegulationCollectionManager.self) private var manager
    @State private var items: [(item: RegulationCollectionItem, summary: EASARegulation?)] = []

    var body: some View {
        List {
            if let notes = collection.notes, !notes.isEmpty {
                Section("Notes") {
                    Text(notes).font(.callout)
                }
            }
            Section("Regulations (\(collection.items.count))") {
                if collection.items.isEmpty {
                    Text("Empty.\nOpen any EASA regulation and tap the folder icon to add it here.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(items, id: \.item.regulationID) { pair in
                        if let summary = pair.summary {
                            NavigationLink(value: SearchHit.regulation(summary)) {
                                RegulationRow(summary: summary)
                            }
                        } else {
                            Text(pair.item.regulationID)
                                .font(.subheadline.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        for i in offsets { manager.removeItem(items[i].item) }
                    }
                }
            }
        }
        .toolbar {
            if !items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    let safeName = collection.name.replacingOccurrences(of: " ", with: "-")
                    Menu {
                        ShareLink(
                            item: Exporter.tempFile(
                                named: "aero-snap-eu-\(safeName).csv",
                                content: Exporter.csv(folder: collection, items: items)
                            ),
                            preview: SharePreview("\(collection.name) (CSV)",
                                                  image: Image(systemName: "tablecells"))
                        ) {
                            Label("Export as CSV", systemImage: "tablecells")
                        }
                        ShareLink(
                            item: Exporter.tempFile(
                                named: "aero-snap-eu-\(safeName).pdf",
                                data: Exporter.pdf(
                                    title: "Aero Snap (EU) — \(collection.name)",
                                    plainText: Exporter.plainText(folder: collection, items: items)
                                )
                            ),
                            preview: SharePreview("\(collection.name) (PDF)",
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
        .task { await loadItems() }
    }

    private func loadItems() async {
        var out: [(RegulationCollectionItem, EASARegulation?)] = []
        for it in collection.items {
            let d = await EASARepository.shared.regulation(byID: it.regulationID)
            out.append((it, d?.summary))
        }
        items = out
    }
}
