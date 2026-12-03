#if Logros
import SwiftUI
import Observation

/// Plugin de O2 Logros e insignias (trait `Logros`).
/// - Evalúa logros únicamente para las características incluidas y activas en el producto.
/// - Como plugin de vista, aporta su pantalla «Logros» en la barra lateral y su ajuste en Ajustes.
@Observable
final class AchievementPlugin: DataPlugin, ViewPlugin {
    let name = "Logros e insignias"

    /// Filtro de característica seleccionado en la pantalla de logros (nil = todas).
    var selectedFeatureFilter: AchievementFeature?

    /// El ajuste «Mostrar logros e insignias». Es del plugin, no de AppConfig:
    /// así el plugin se añade sin tocar el núcleo.
    var showAchievements: Bool {
        didSet {
            defaults.set(showAchievements, forKey: Self.showAchievementsKey)
            // En Linux y Windows, UserDefaults escribe en disco más tarde: lo forzamos ya.
            defaults.synchronize()
        }
    }

    @ObservationIgnored private let config: AppConfig
    @ObservationIgnored private let library: BookListViewModel
    @ObservationIgnored private let defaults: UserDefaults

    private static let showAchievementsKey = "showAchievements"

    init(
        config: AppConfig,
        library: BookListViewModel,
        defaults: UserDefaults = .standard
    ) {
        self.config = config
        self.library = library
        self.defaults = defaults
        showAchievements = defaults.object(forKey: Self.showAchievementsKey) as? Bool ?? true
    }

    /// Todos los logros correspondientes a las características presentes en el producto.
    var achievements: [AchievementStatus] {
        AchievementCatalog.evaluate(library: library, config: config)
    }

    /// Características que tienen al menos un logro en el producto actual, en orden de aparición.
    var availableFeatures: [AchievementFeature] {
        var seen: Set<AchievementFeature> = []
        return achievements.compactMap { status in
            guard seen.insert(status.definition.feature).inserted else { return nil }
            return status.definition.feature
        }
    }

    /// Logros filtrados por la característica seleccionada (si sigue disponible).
    var filteredAchievements: [AchievementStatus] {
        let all = achievements
        guard let filter = selectedFeatureFilter,
              availableFeatures.contains(filter) else {
            return all
        }
        return all.filter { $0.definition.feature == filter }
    }

    var unlockedCount: Int {
        achievements.filter(\.isUnlocked).count
    }

    var totalCount: Int {
        achievements.count
    }

    var completionRatio: Double {
        guard totalCount > 0 else { return 0 }
        return Double(unlockedCount) / Double(totalCount)
    }

    // MARK: - ViewPlugin: las vistas que el plugin aporta

    var isEnabled: Bool { showAchievements }

    func bookRowView(for book: Book) -> EmptyView { EmptyView() }
    func bookDetailView(for book: Book) -> EmptyView { EmptyView() }
    func libraryView() -> EmptyView { EmptyView() }

    var screenTitle: String? { "Logros" }
    var screenSystemImage: String { "trophy.fill" }

    func screenView() -> AchievementsView {
        AchievementsView(plugin: self)
    }

    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar logros e insignias",
            subtitle: "Desbloquea insignias según tu actividad lectora",
            systemImage: "trophy.fill",
            isOn: Binding(
                get: { self.showAchievements },
                set: { self.showAchievements = $0 }
            )
        )
    }
}
#endif
