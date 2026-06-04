import SwiftUI

struct AboutView: View {
    @Environment(PurchaseManager.self) private var purchaseManager
    @State private var meta: [String: String] = [:]
    @State private var detector = SecretTapDetector()
    @State private var secretToast: String?

    private let appVersion: String = {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }()

    var body: some View {
        List {
            heroSection
            whatItDoesSection
            usageExamplesSection
            disclaimerSection
            databaseSection
            sourcesSection
            privacySection
            creditsSection
            contactSection
        }
        .themedListBackground()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .top) {
            if let msg = secretToast {
                Text(msg)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: secretToast)
        .task {
            meta = await EASARepository.shared.databaseMeta()
            detector.onSuccess = {
                let nowUnlocked = purchaseManager.debugToggleUnlock()
                Haptics.notification(.success)
                secretToast = nowUnlocked
                    ? "🛠 Supporter unlocked (debug)"
                    : "🔒 Supporter relocked (debug)"
                Task {
                    try? await Task.sleep(for: .seconds(1.8))
                    secretToast = nil
                }
            }
        }
    }

    // MARK: - Hero

    private var heroSection: some View {
        Section {
            VStack(spacing: 14) {
                hero
                Text("Aero Snap (EU)")
                    .font(.title2.bold())
                Text("Version \(appVersion)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    // Hidden trigger: 6 taps as 3 double-tap pairs with
                    // ~2s gaps between pairs unlocks/relocks supporter
                    // for debug + App Store review. See SecretTapDetector.
                    .contentShape(Rectangle())
                    .onTapGesture { detector.registerTap() }
                    .accessibilityHidden(true)
                Text("Every EASA Part, AMC/GM, and TCDS — offline, on the hangar floor.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .listRowBackground(Color.clear)
        }
    }

    @ViewBuilder private var hero: some View {
        if let img = UIImage.appIcon {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: 84, height: 84)
                Image(systemName: "airplane")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
    }

    // MARK: - What it does

    private var whatItDoesSection: some View {
        Section("What it does") {
            VStack(alignment: .leading, spacing: 10) {
                bullet("Search EASA Easy Access Rules by regulation ID (e.g. 145.A.50), Part, topic, or full text.")
                bullet("Browse Part-M, Part-145, Part-66, Part-147, Part-CAMO, Part-CAO, Part-ML, and Part-21 in a tree view.")
                bullet("AMC & GM (Acceptable Means of Compliance + Guidance Material) shown inline with each rule, EASA-style.")
                bullet("Part-66 license reference — categories (A / B1.x / B2 / B3 / C / L), modules 1–17, privileges.")
                bullet("Look up EASA Type Certificate Data Sheets for ~3,000 EU-certified aircraft, engines, propellers.")
                bullet("Maintain folders per registration with your own compliance notes; export to PDF or CSV.")
                bullet("Works fully offline. No account. No ads. No tracking.")
                bullet("⚠️ Airworthiness Directives are NOT bundled — subscribe to EASA Safety Publications Tool (ad.easa.europa.eu) for real-time AD alerts.")
            }
            .font(.callout)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Usage examples

    private var usageExamplesSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                useCase(
                    icon: "wrench.and.screwdriver.fill",
                    iconColor: .blue,
                    title: "Certificate of Release to Service (Part-145 B1.1 mechanic)",
                    steps: [
                        "Search → **Topic** → \"Release to Service\"",
                        "Open Part-145 145.A.50 + Part-66 66.A.20(a)(2) side-by-side; AMC + GM render inline",
                        "Copy the citation into the CRS log; star both rules for tomorrow's audit prep"
                    ]
                )
                useCase(
                    icon: "folder.fill.badge.person.crop",
                    iconColor: .teal,
                    title: "Part-145 quality-audit prep (organisation Quality Manager)",
                    steps: [
                        "**Parts** → Part-145 → walk Subpart A + B section-by-section",
                        "Add each scoped section to a **Collection** named \"Audit Checklist 2026-Q3\"",
                        "Export the collection to PDF/CSV the night before the auditor visit"
                    ]
                )
                useCase(
                    icon: "book.fill",
                    iconColor: .orange,
                    title: "Direct regulation lookup (line maintenance, no Wi-Fi)",
                    steps: [
                        "**Search** → switch to **Regulation** mode → \"M.A.301\"",
                        "Continuing-airworthiness tasks listed with AMC1 + GM1 attached",
                        "Copy as plain citation or toggle EASA reference style in Settings → Copy Format"
                    ]
                )
                useCase(
                    icon: "airplane.circle.fill",
                    iconColor: .purple,
                    title: "Type-rating prep (Part-66 B1.1 → B2)",
                    steps: [
                        "**Part-66 License** browser → compare B1.1 vs B2 required modules",
                        "Difference: Module 13 (Aircraft Aerodynamic Structures and Systems) + 14 (Propulsion)",
                        "Star both module pages; study material links open in Safari"
                    ]
                )
            }
            .padding(.vertical, 4)
        } header: {
            Text("How people use it")
        } footer: {
            Text("Five search modes cover almost every lookup a Part-66 mechanic, Part-CAMO airworthiness manager, or Part-147 instructor reaches for on the hangar floor.")
                .font(.footnote)
        }
    }

    private func useCase(icon: String, iconColor: Color,
                         title: String, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(iconColor)
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i + 1).")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.tertiary)
                            .frame(width: 16, alignment: .trailing)
                        Text(LocalizedStringKey(step))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.leading, 26)
        }
    }

    // MARK: - Disclaimer / Terms

    private var disclaimerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                clause(
                    title: "Reference only — not the controlled document.",
                    body: "Aero Snap (EU) bundles a snapshot of EASA Easy Access Rules and related EU public-sector material for fast offline lookup. It is **not** an authoritative source. For any compliance decision, Certificate of Release to Service, or signed maintenance record, consult the official EASA document via the in-app \"Open on EASA\" link or via easa.europa.eu/document-library."
                )
                clause(
                    title: "Not affiliated with EASA.",
                    body: "Aero Snap (EU) is an independent reference app. The European Union Aviation Safety Agency, the European Commission, and EU institutions have not reviewed, endorsed, or approved this app. EU documents are reused under Commission Decision 2011/833/EU (free reuse of European Commission documents)."
                )
                clause(
                    title: "Airworthiness Directives are NOT bundled.",
                    body: "EASA ADs are issued bi-weekly and missed compliance can suspend a maintenance licence or organisation approval. This app's quarterly bundle cadence is not safe for AD compliance. Subscribe to the EASA Safety Publications Tool (ad.easa.europa.eu) and your national aviation authority for real-time alerts."
                )
                clause(
                    title: "Use at your own risk; the certifying staff is responsible for compliance.",
                    body: "Aero Snap (EU) is provided \"as is\" without warranty of any kind, express or implied. The user — Part-66 certifying staff, Part-145 organisation, Part-CAMO airworthiness review staff, Part-21 design organisation — is solely responsible for verifying applicability and compliance with all current EASA regulations, ADs, AMCs, GMs, TCDS, and Service Bulletins against the official source before acting."
                )
                clause(
                    title: "Snapshots age. Verify currency.",
                    body: "The bundled dataset reflects the EASA corpus as of the build date shown below (\(meta["build_date"] ?? "—"), dataset \(meta["dataset_version"] ?? "—")). New Revisions issued after this date are not present until the next app update. Always cross-check against easa.europa.eu for the latest Easy Access Rules revisions on safety-critical work."
                )
            }
            .padding(.vertical, 4)
        } header: {
            Text("Use & disclaimer")
        } footer: {
            Text("Reading the five clauses above takes about a minute. They exist so the app can ship — and so you stay compliant when you use it.")
                .font(.footnote)
        }
    }

    // MARK: - Database

    private var databaseSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("Aero Snap (EU) ships with a self-contained SQLite snapshot of the EASA Easy Access Rules corpus. Every search, browse, and lookup runs against this local file — no network round-trip, no API key, no rate limit.")
                    .font(.callout)

                Divider()

                statRow("EASA Regulation sections", meta["count_easa_regulations"], detail: "Part-M / 145 / 66 / 147 / CAMO / CAO / ML / 21 (Easy Access Rules)")
                statRow("AMC & GM entries", meta["count_amc_gm"], detail: "Acceptable Means of Compliance + Guidance Material, inline with each rule")
                statRow("Type Certificate Data Sheets", meta["count_type_certificates"], detail: "EASA-certified aircraft / engines / propellers")
                statRow("Certification Specifications", meta["count_certification_specs"], detail: "CS-25 / CS-23 / CS-E / CS-P metadata (PDF bodies external)")
                statRow("Part-66 license categories", meta["count_part66_categories"], detail: "A / B1.x / B2 / B3 / C / L with module mapping")
                statRow("Topic index entries", meta["count_topics"], detail: "Release to Service, Component Maintenance, Type Rating, …")

                Divider()

                clauseInline(
                    title: "Why Airworthiness Directives are not bundled",
                    body: "EASA ADs are issued bi-weekly. A quarterly app-bundle refresh would lag by up to 90 days — long enough that a missed AD could suspend a Part-66 licence or Part-145 approval. AD compliance must go through ad.easa.europa.eu and your national aviation authority's alert channel."
                )
                clauseInline(
                    title: "How TCDS coverage works",
                    body: "EASA's TCDS catalog covers ~3,000 type certificates. Aero Snap (EU) ships metadata (number, manufacturer, models, certification basis); full PDFs open via the in-app \"Open on EASA\" link."
                )
                clauseInline(
                    title: "How often the bundle updates",
                    body: "Targeting one bundle refresh per Easy Access Rules major revision (typically twice a year). For time-critical between-revision changes, the in-app links open the live document on easa.europa.eu."
                )

                Divider()

                LabeledContent("Schema version", value: meta["schema_version"] ?? "—")
                LabeledContent("Dataset version", value: meta["dataset_version"] ?? "—")
                LabeledContent("Built", value: meta["build_date"] ?? "—")
            }
            .padding(.vertical, 4)
        } header: {
            Text("Database")
        } footer: {
            Text("All bundled EASA and EUR-Lex documents are reused under Commission Decision 2011/833/EU (free reuse of European Commission documents).")
                .font(.footnote)
        }
    }

    // MARK: - Sources

    private var sourcesSection: some View {
        Section {
            sourceRow("EASA Easy Access Rules",
                      source: "EASA Document Library (XML)",
                      url: URL(string: "https://www.easa.europa.eu/en/document-library/easy-access-rules")!)
            sourceRow("EU Regulations (Basic + Initial + Continuing Airworthiness)",
                      source: "EUR-Lex",
                      url: URL(string: "https://eur-lex.europa.eu/")!)
            sourceRow("Type Certificate Data Sheets",
                      source: "EASA TCDS catalog",
                      url: URL(string: "https://www.easa.europa.eu/en/document-library/type-certificates")!)
            sourceRow("Certification Specifications (CS-XX)",
                      source: "EASA Document Library",
                      url: URL(string: "https://www.easa.europa.eu/en/document-library/certification-specifications")!)
            sourceRow("Airworthiness Directives (not bundled — live link)",
                      source: "EASA Safety Publications Tool",
                      url: URL(string: "https://ad.easa.europa.eu/")!)
        } header: {
            Text("Data sources")
        } footer: {
            Text("Tap any source to open it in Safari. EU documents are reused under Commission Decision 2011/833/EU.")
                .font(.footnote)
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {
        Section("Privacy") {
            VStack(alignment: .leading, spacing: 8) {
                Text("No analytics. No tracking. No account. No ads. Favorites, folders, and notes live only on this device.")
                    .font(.callout)
                Text("The only outgoing network call is the optional StoreKit supporter purchase — and the \"Open on Federal Register\" / \"Official PDF\" links you tap yourself.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
            Link(destination: privacyURL) {
                Label("Full Privacy Policy", systemImage: "hand.raised.fill")
            }
        }
    }

    // MARK: - Credits

    private var creditsSection: some View {
        Section("Credits") {
            VStack(alignment: .leading, spacing: 8) {
                Text("EU sister of **Aero Snap** (US/FAA). Part of the Snap Series — sibling apps include ICD Snap, DOT Snap, LOINC Snap, and others.")
                    .font(.callout)
                Text("Thanks to EASA and the Publications Office of the European Union for keeping the Easy Access Rules corpus freely accessible in XML form, and to the Part-66 / Part-145 / Part-CAMO community whose audit checklists and AMC walk-throughs shaped the search ergonomics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Contact

    private var contactSection: some View {
        Section("Contact") {
            Link(destination: URL(string: "mailto:dui0828@gmail.com")!) {
                Label("dui0828@gmail.com", systemImage: "envelope.fill")
            }
            Link(destination: URL(string: "https://github.com/RangeAreaScent/Aero-Snap-EU")!) {
                Label("github.com/RangeAreaScent/Aero-Snap-EU", systemImage: "chevron.left.forwardslash.chevron.right")
            }
        }
    }

    // MARK: - Helpers

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("•").foregroundStyle(.secondary)
            Text(text)
        }
    }

    private func clause(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.callout.weight(.semibold))
            Text(LocalizedStringKey(body))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func clauseInline(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(body)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func statRow(_ label: String, _ raw: String?, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(formatCount(raw))
                .font(.body.monospacedDigit().weight(.semibold))
                .foregroundStyle(.tint)
        }
    }

    private func sourceRow(_ label: String, source: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(source)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.up.right.square")
                    .font(.caption)
                    .foregroundStyle(.tint)
            }
        }
    }

    private func formatCount(_ raw: String?) -> String {
        guard let raw, let n = Int(raw) else { return "—" }
        return n.formatted(.number)
    }

    private var privacyURL: URL {
        URL(string: "https://rangeareascent.github.io/Snap_Series/aerosnapeu/privacy/")!
    }
}
