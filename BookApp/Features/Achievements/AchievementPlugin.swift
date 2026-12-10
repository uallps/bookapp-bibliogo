#if Logros
import SwiftUI
import Observation

/// Plugin de O2 Logros e insignias (trait `Logros`).
/// - Guarda en `achievements.json` los identificadores de los logros desbloqueados
///   para que un logro ya conseguido no vuelva a bloquearse aunque cambien los datos.
/// - Evalúa logros únicamente para las características incluidas y activas en el producto.
/// - Como plugin de vista, aporta su pantalla «Logros» en la barra lateral y su ajuste en Ajustes.
@Observable
final class AchievementPlugin: DataPlugin, ViewPlugin {
    let name = "Logros e insignias"

    /// Identificadores de logros desbloqueados persistidos en `achievements.json`.
    private(set) var data = AchievementData() {
        didSet { save() }
    }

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
    @ObservationIgnored private let storageProvider: AchievementStorageProvider
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let registry: PluginRegistry
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    private static let showAchievementsKey = "showAchievements"

    init(
        config: AppConfig,
        library: BookListViewModel,
        storageProvider: AchievementStorageProvider = JSONAchievementStorageProvider(),
        defaults: UserDefaults = .standard,
        registry: PluginRegistry = .shared
    ) {
        self.config = config
        self.library = library
        self.storageProvider = storageProvider
        self.defaults = defaults
        self.registry = registry
        showAchievements = defaults.object(forKey: Self.showAchievementsKey) as? Bool ?? true
        Task { await loadAchievements() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init(config: context.config, library: context.library, registry: context.registry)
    }

    /// Carga los logros guardados la primera vez y registra los que ya se cumplan.
    func loadAchievements() async {
        guard !loaded else { return }
        loaded = true
        do {
            data = try await storageProvider.loadAchievements()
        } catch {
            print("No se han cargado los logros: \(error)")
        }
        syncUnlockedAchievements()
    }

    /// Todos los logros correspondientes a las características presentes en el producto.
    var achievements: [AchievementStatus] {
        AchievementCatalog.evaluate(
            library: library,
            config: config,
            unlockedIDs: data.unlockedIDs,
            registry: registry
        )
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

    /// Persiste cualquier logro que se haya desbloqueado ahora y aún no estuviera guardado.
    func syncUnlockedAchievements() {
        let currentUnlocked = Set(achievements.filter(\.isUnlocked).map(\.id))
        let newlyUnlocked = currentUnlocked.subtracting(data.unlockedIDs)
        guard !newlyUnlocked.isEmpty else { return }
        data.unlockedIDs.formUnion(newlyUnlocked)
    }

    // MARK: - DataPlugin: registra nuevos desbloqueos ante cambios en el Core

    func didChangeStatus(of book: Book, from oldStatus: ReadingStatus) {
        syncUnlockedAchievements()
    }

    func didDeleteBook(id: UUID) {
        syncUnlockedAchievements()
    }

    // MARK: - Guardado en segundo plano

    private func save() {
        let data = data
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveAchievements(data)
            } catch {
                print("No se han guardado los logros: \(error)")
            }
        }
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
