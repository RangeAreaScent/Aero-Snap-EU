import SwiftUI

/// Part-66 licence reference screen.
///
/// Stage 2.5 (2026-06-03): lists the 13 categories (A1/A2/A3/A4 +
/// B1.1-1.4 + B2 / B2L / B3 + C + L) and the 22 modules (1-17 with
/// the 7A/7B, 11A/11B/11C and 17A/17B splits) seeded from Annex III
/// of Regulation (EU) 1321/2014. Tap a row → detail screen.
struct Part66ReferenceView: View {
    @State private var categories: [Part66Category] = []
    @State private var modules: [Part66Module] = []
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
            } else {
                Section {
                    ForEach(categories) { cat in
                        NavigationLink {
                            Part66CategoryDetailView(category: cat, allModules: modules)
                        } label: {
                            categoryRow(cat)
                        }
                        .themedRowBackground()
                    }
                } header: {
                    Text("Categories (\(categories.count))")
                } footer: {
                    Text("Part-66 grants licence privileges by category. A = line maintenance; B1 = mechanical (full); B2 = avionics; B3 = piston ≤ 2 t; C = base-maintenance management; L = sailplanes / balloons / ELA1 / ELA2.")
                }

                Section {
                    ForEach(modules) { mod in
                        NavigationLink {
                            Part66ModuleDetailView(module: mod, allCategories: categories)
                        } label: {
                            moduleRow(mod)
                        }
                        .themedRowBackground()
                    }
                } header: {
                    Text("Modules (\(modules.count))")
                } footer: {
                    Text("The Part-66 theoretical syllabus. Categories list the modules they require under \"Related modules\". Modules 7/11/17 carry letter splits because the Annex III scope differs between A/B1 turbine, A/B1 piston and B3.")
                }
            }
        }
        .themedListBackground()
        .navigationTitle("Part-66 Licence")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            async let c = EASARepository.shared.allPart66Categories()
            async let m = EASARepository.shared.allPart66Modules()
            self.categories = await c
            self.modules = await m
            self.loaded = true
        }
    }

    @ViewBuilder
    private func categoryRow(_ c: Part66Category) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(c.name).font(.headline)
            if let mods = c.relatedModules {
                Text("Modules: \(mods)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func moduleRow(_ m: Part66Module) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("Module \(m.number)")
                    .font(.subheadline.monospaced().weight(.semibold))
                Spacer()
                if let req = m.requiredFor {
                    Text(req)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            Text(m.name)
                .font(.body)
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 2)
    }
}

struct Part66CategoryDetailView: View {
    let category: Part66Category
    let allModules: [Part66Module]

    private var modulesForCategory: [Part66Module] {
        let want = Set((category.relatedModules ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) })
        return allModules.filter { want.contains($0.number) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(category.name).font(.title3.bold())

                if let p = category.privileges {
                    section("Privileges (Part-66.A.20)", body: p)
                }
                if let e = category.basicExperience {
                    section("Basic experience (Part-66.A.30)", body: e)
                }
                if !modulesForCategory.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Required modules")
                            .font(.caption.bold().smallCaps())
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(modulesForCategory) { mod in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(mod.number)
                                        .font(.caption.monospaced().weight(.semibold))
                                        .frame(width: 36, alignment: .leading)
                                    Text(mod.name)
                                        .font(.callout)
                                    Spacer()
                                }
                            }
                        }
                    }
                } else if let raw = category.relatedModules, !raw.isEmpty {
                    section("Required modules", body: raw)
                }
            }
            .padding()
        }
        .navigationTitle(category.code)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func section(_ title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption.bold().smallCaps())
                .foregroundStyle(.secondary)
            Text(body)
                .font(.callout)
                .textSelection(.enabled)
        }
    }
}

struct Part66ModuleDetailView: View {
    let module: Part66Module
    let allCategories: [Part66Category]

    /// Categories whose `relatedModules` CSV lists this module's number.
    private var requiringCategories: [Part66Category] {
        allCategories.filter { cat in
            (cat.relatedModules ?? "")
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .contains(module.number)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Module \(module.number)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    Text(module.name).font(.title3.bold())
                }

                if let d = module.description {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Scope")
                            .font(.caption.bold().smallCaps())
                            .foregroundStyle(.secondary)
                        Text(d)
                            .font(.callout)
                            .textSelection(.enabled)
                    }
                }

                if !requiringCategories.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Required for")
                            .font(.caption.bold().smallCaps())
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(requiringCategories) { cat in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(cat.code)
                                        .font(.caption.monospaced().weight(.semibold))
                                        .frame(width: 56, alignment: .leading)
                                    Text(cat.name.replacingOccurrences(of: cat.code + " — ", with: ""))
                                        .font(.callout)
                                    Spacer()
                                }
                            }
                        }
                    }
                } else if let raw = module.requiredFor, !raw.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Required for")
                            .font(.caption.bold().smallCaps())
                            .foregroundStyle(.secondary)
                        Text(raw)
                            .font(.callout.monospaced())
                    }
                }
            }
            .padding()
        }
        .navigationTitle(module.number)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { Part66ReferenceView() }
}
