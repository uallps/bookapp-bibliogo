#if Logros
import SwiftUI

/// O2 Logros e insignias: muestra únicamente los logros correspondientes
/// a las características incluidas en el producto actual.
struct AchievementsView: View {
    var plugin: AchievementPlugin

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    private var featureFilterRawBinding: Binding<String> {
        Binding(
            get: { plugin.selectedFeatureFilter?.rawValue ?? "Todas" },
            set: { newValue in
                if newValue == "Todas" {
                    plugin.selectedFeatureFilter = nil
                } else {
                    plugin.selectedFeatureFilter = AchievementFeature(rawValue: newValue)
                }
            }
        )
    }

    var body: some View {
#if !canImport(SwiftOpenUI)
        appleAchievementsBody
            .onAppear { plugin.syncUnlockedAchievements() }
#else
        openUIAchievementsBody
            .onAppear { plugin.syncUnlockedAchievements() }
#endif
    }

#if !canImport(SwiftOpenUI)
    private var appleAchievementsBody: some View {
        ZStack {
            Color.bookBackground(for: colorScheme)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    editorialHeader
                    summaryCard
                    featureFilterBar

                    VStack(spacing: 12) {
                        ForEach(plugin.filteredAchievements) { status in
                            achievementCard(status)
                        }
                    }
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 18)
                .frame(maxWidth: 740)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
    }

    private var horizontalPadding: CGFloat {
#if os(macOS)
        return 28
#else
        return 18
#endif
    }

    private var editorialHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill")
                    .font(.caption2)
                    .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                Text("LOGROS E INSIGNIAS")
                    .font(.caption2.weight(.bold))
                    .tracking(1.3)
                    .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
            }

            Text("Tus Logros")
                .font(.system(size: 30, weight: .bold, design: .serif))
                .foregroundColor(.primary)

            Text("Insignias adaptadas a las características activas de tu edición de BiblioGo.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PROGRESO GENERAL")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                    Text("\(plugin.unlockedCount) de \(plugin.totalCount) desbloqueados")
                        .font(.system(.title3, design: .serif).bold())
                }
                Spacer()
                Text("\(Int(plugin.completionRatio * 100))%")
                    .font(.system(.title2, design: .serif).bold())
                    .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
            }

            ProgressView(value: plugin.completionRatio)
                .tint(Color.bookAccentAdaptive(for: colorScheme))
        }
        .biblioCard(scheme: colorScheme, cornerRadius: 18, padding: 18)
    }

    private var featureFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "Todas", isSelected: plugin.selectedFeatureFilter == nil) {
                    plugin.selectedFeatureFilter = nil
                }
                ForEach(plugin.availableFeatures) { feature in
                    filterChip(
                        title: feature.rawValue,
                        isSelected: plugin.selectedFeatureFilter == feature
                    ) {
                        plugin.selectedFeatureFilter = feature
                    }
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSelected ? Color.bookAccent : Color.bookSageSurface(for: colorScheme))
                )
                .foregroundColor(isSelected ? .white : Color.bookSageForeground(for: colorScheme))
        }
        .buttonStyle(.plain)
    }

    private func achievementCard(_ status: AchievementStatus) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(status.isUnlocked ? Color.bookStarSurface(for: colorScheme) : Color.bookSageSurface(for: colorScheme).opacity(0.6))
                    .frame(width: 48, height: 48)
                Image(systemName: status.definition.systemImage)
                    .font(.title3)
                    .foregroundColor(status.isUnlocked ? Color.bookStar : .secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(status.definition.title)
                        .font(.system(.headline, design: .serif))
                        .foregroundColor(.primary)

                    Spacer()

                    Text(status.definition.feature.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(Color.bookSageForeground(for: colorScheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.bookSageSurface(for: colorScheme)))
                }

                Text(status.definition.description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                HStack(spacing: 10) {
                    if status.isUnlocked {
                        Label("Desbloqueado", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                    } else {
                        ProgressView(value: status.progressRatio)
                            .tint(Color.bookAccentAdaptive(for: colorScheme))
                        Text("\(status.clampedCurrent)/\(status.target)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top, 2)
            }
        }
        .opacity(status.isUnlocked ? 1.0 : 0.85)
        .biblioCard(scheme: colorScheme, cornerRadius: 16, padding: 16)
    }
#endif

    private var openUIAchievementsBody: some View {
        Form {
            Section(header: Text("Resumen")) {
                Text("Desbloqueados: \(plugin.unlockedCount) de \(plugin.totalCount) (\(Int(plugin.completionRatio * 100))%)")
                    .font(.headline)

                Picker("Característica", selection: featureFilterRawBinding) {
                    Text("Todas").tag("Todas")
                    ForEach(plugin.availableFeatures) { feature in
                        Text(feature.rawValue).tag(feature.rawValue)
                    }
                }
            }

            Section(header: Text("Insignias")) {
                ForEach(plugin.filteredAchievements) { status in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(status.definition.title)
                                .font(.headline)
                            Spacer()
                            Text(status.isUnlocked ? "Desbloqueado" : "\(status.clampedCurrent)/\(status.target)")
                                .bookCaption(color: status.isUnlocked ? .green : .secondary)
                        }
                        Text("\(status.definition.feature.rawValue) · \(status.definition.description)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Logros")
    }
}
#endif
