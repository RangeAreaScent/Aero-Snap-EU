import SwiftUI

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding: Bool = false

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 48)

                    appIconView

                    Spacer(minLength: 20)

                    Text("Aero Snap (EU)")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)

                    Spacer(minLength: 8)

                    Text("Every EASA Part, AMC/GM, and TCDS — offline, on the hangar floor.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    Spacer(minLength: 48)

                    VStack(spacing: 20) {
                        FeatureRow(
                            symbolName: "magnifyingglass",
                            iconColor: .blue,
                            text: "**EASA Easy Access Rules** — search Part-M / 145 / 66 / 147 / CAMO / CAO / ML / Part-21 by regulation ID, Part, topic, or full text"
                        )
                        FeatureRow(
                            symbolName: "book.fill",
                            iconColor: .orange,
                            text: "**AMC + GM inline**, **EASA TCDS** catalog (~3,000 types), **CS-XX** metadata, all browsable offline"
                        )
                        FeatureRow(
                            symbolName: "person.text.rectangle.fill",
                            iconColor: .teal,
                            text: "**Part-66 license reference** — categories (A / B1.x / B2 / B3 / C / L) and modules 1–17 with privileges"
                        )
                        FeatureRow(
                            symbolName: "wifi.slash",
                            iconColor: .purple,
                            text: "100% offline. No ads, no account, no tracking. Optional supporter unlock for premium themes"
                        )
                    }
                    .padding(.horizontal, 32)

                    Spacer(minLength: 32)

                    // Primary CTA goes BEFORE the fine-print disclaimer so
                    // it stays above the fold on standard 6.1" iPhone
                    // screens. The disclaimer is read-when-curious, the
                    // button is tap-now.
                    Button {
                        hasSeenOnboarding = true
                    } label: {
                        Text("Get Started")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                    }
                    .padding(.horizontal, 24)

                    Spacer(minLength: 24)

                    Text("Built for Part-66 certifying staff, Part-145 organisations, and Part-CAMO airworthiness reviewers. ⚠️ EASA ADs are NOT bundled — subscribe to ad.easa.europa.eu for real-time alerts. If Aero Snap (EU) saves you time on the line, consider supporting development.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    Spacer(minLength: 32)
                }
                .frame(minHeight: geometry.size.height)
            }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
    }

    private var appIconView: some View {
        Group {
            if let uiImage = UIImage.appIcon {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.accentColor)
                        .frame(width: 96, height: 96)
                    Image(systemName: "airplane")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
    }
}

private struct FeatureRow: View {
    let symbolName: String
    let iconColor: Color
    let text: String

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(iconColor)
            }
            // `LocalizedStringKey` parses **bold** markdown inline so
            // each row can highlight the count without a separate Text.
            Text(LocalizedStringKey(text))
                .font(.body)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }
}
