import SwiftUI

/// Certification Specifications (CS-XX) reference screen.
///
/// Stage 3 (2026-06-03): lists the ~22 EASA CS documents — the
/// airworthiness design standards every TCDS row's
/// `certification_basis` field references. Bodies are not bundled
/// (huge PDFs); each row opens the authoritative EASA Document
/// Library page in Safari.
struct CSReferenceView: View {
    @State private var specs: [CertificationSpec] = []
    @State private var loaded = false

    var body: some View {
        List {
            if !loaded {
                Section {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }
            } else if specs.isEmpty {
                ContentUnavailableView(
                    "No certification specifications bundled",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("The bundled SQLite has no CS-XX rows. Rebuild the data pipeline with `--cs cs_seed.jsonl`.")
                )
            } else {
                Section {
                    ForEach(specs) { spec in
                        NavigationLink {
                            CSDetailView(spec: spec)
                        } label: {
                            csRow(spec)
                        }
                        .themedRowBackground()
                    }
                } footer: {
                    Text("CS-XX are the EASA design standards every TCDS in the catalog is certified against. Bodies are very large PDFs — each entry opens on the EASA Document Library in Safari.")
                }
            }
        }
        .themedListBackground()
        .navigationTitle("Certification Specs")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            self.specs = await EASARepository.shared.allCertificationSpecs()
            self.loaded = true
        }
    }

    @ViewBuilder
    private func csRow(_ s: CertificationSpec) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(s.code)
                    .font(.headline.monospaced())
                Spacer()
                if let amdt = s.currentAmendment {
                    Text(amdt)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            Text(s.name)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
    }
}

struct CSDetailView: View {
    let spec: CertificationSpec

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(spec.code)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    Text(spec.name).font(.title3.bold())
                }

                HStack(spacing: 12) {
                    if let amdt = spec.currentAmendment {
                        Label(amdt, systemImage: "number.square")
                    }
                    if let date = spec.issueDate {
                        Label(date, systemImage: "calendar")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                if let description = spec.description {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Scope")
                            .font(.caption.bold().smallCaps())
                            .foregroundStyle(.secondary)
                        Text(description)
                            .font(.callout)
                            .textSelection(.enabled)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Label("Full text on EASA Document Library",
                          systemImage: "book.closed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("CS-XX bodies are very large PDFs (hundreds of pages). Aero Snap (EU) bundles metadata only — open the authoritative document on EASA's site.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let url = spec.pdfURL {
                        Link(destination: url) {
                            Label("Open on EASA", systemImage: "safari")
                                .font(.callout.bold())
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(spec.code)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { CSReferenceView() }
}
