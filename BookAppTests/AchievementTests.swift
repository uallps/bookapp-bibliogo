#if Logros
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de logros desbloqueados (O2).
final class SpyAchievementStorageProvider: AchievementStorageProvider {
    var dataToLoad: AchievementData?
    private(set) var savedData: [AchievementData] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(dataToLoad: AchievementData? = nil) {
        self.dataToLoad = dataToLoad
    }

    func loadAchievements() async throws -> AchievementData {
        guard let dataToLoad else { throw SimulatedError() }
        return dataToLoad
    }

    func saveAchievements(_ data: AchievementData) async throws {
        savedData.append(data)
    }
}

/// O2 Logros: el estado individual y el catálogo evaluador.
@Suite("Logros: AchievementCatalog", .serialized)
final class AchievementCatalogTests {
    static let suiteName = "BookAppTests.AchievementCatalog"
    let defaults: UserDefaults
    let config: AppConfig

    init() {
        defaults = makeDefaults(Self.suiteName)
        config = AppConfig(defaults: defaults)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    func makeLibrary(books: [Book] = [], registry: PluginRegistry = PluginRegistry()) async -> BookListViewModel {
        await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
    }

    @Test("AchievementStatus calcula progreso, tope y desbloqueo previo")
    func achievementStatusProperties() {
        let def = AchievementDefinition(
            id: "test", title: "Prueba", description: "", systemImage: "star",
            feature: .core, target: 5
        )

        let partial = AchievementStatus(definition: def, current: 2)
        #expect(!partial.isUnlocked)
        #expect(partial.progressRatio == 0.4)
        #expect(partial.clampedCurrent == 2)

        let exceeded = AchievementStatus(definition: def, current: 8)
        #expect(exceeded.isUnlocked)
        #expect(exceeded.progressRatio == 1.0)
        #expect(exceeded.clampedCurrent == 5)

        let keptUnlocked = AchievementStatus(definition: def, current: 0, isPreviouslyUnlocked: true)
        #expect(keptUnlocked.isUnlocked)
        #expect(keptUnlocked.progressRatio == 1.0)
        #expect(keptUnlocked.clampedCurrent == 5)
    }

    @Test("Evalúa los logros del núcleo según los libros y sus estados")
    func coreAchievements() async throws {
        let books = [
            Book(title: "Libro 1", status: .terminado),
            Book(title: "Libro 2", status: .terminado),
            Book(title: "Libro 3", status: .leyendo),
            Book(title: "Libro 4", status: .pendiente),
        ]
        let registry = PluginRegistry()
        let library = await makeLibrary(books: books, registry: registry)

        let results = AchievementCatalog.evaluate(library: library, registry: registry)
        let byID = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0) })

        let fiveFinished = try #require(byID["core_five_finished"])
        let tenBooks = try #require(byID["core_ten_books"])

        #expect(try #require(byID["core_first_book"]).isUnlocked)
        #expect(try #require(byID["core_first_finished"]).isUnlocked)
        #expect(fiveFinished.current == 2)
        #expect(!fiveFinished.isUnlocked)
        #expect(tenBooks.current == 4)
        #expect(!tenBooks.isUnlocked)
    }

    @Test("Reúne las metas de las características del producto, agrupadas por su nombre")
    func gathersMilestonesFromProviders() async throws {
        let registry = PluginRegistry()
        registry.register(FakeMilestoneProvider(name: "Característica A", milestones: [
            Milestone(id: "a_1", title: "Uno", description: "", systemImage: "star", target: 1, current: 1),
            Milestone(id: "a_2", title: "Dos", description: "", systemImage: "star", target: 3, current: 1),
        ]))
        registry.register(FakeMilestoneProvider(name: "Característica B", milestones: [
            Milestone(id: "b_1", title: "Tres", description: "", systemImage: "star", target: 2, current: 5),
        ]))
        let library = await makeLibrary(registry: registry)

        let results = AchievementCatalog.evaluate(library: library, registry: registry)
        let byID = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0) })

        // Primero los del Core, después los de cada característica en orden y al final el meta-logro.
        #expect(results.map(\.id).suffix(4) == ["a_1", "a_2", "b_1", "o2_collector"])
        #expect(try #require(byID["a_1"]).isUnlocked)
        #expect(try !#require(byID["a_2"]).isUnlocked)
        #expect(try #require(byID["b_1"]).isUnlocked)
        #expect(byID["a_2"]?.definition.feature == AchievementFeature(rawValue: "Característica A"))
        #expect(byID["b_1"]?.definition.feature == AchievementFeature(rawValue: "Característica B"))
    }

    @Test("Una característica apagada (sin metas) no aporta logros")
    func disabledFeatureAddsNothing() async {
        let registry = PluginRegistry()
        registry.register(FakeMilestoneProvider(name: "Apagada", milestones: []))
        let library = await makeLibrary(registry: registry)

        let features = Set(AchievementCatalog.evaluate(library: library, registry: registry)
            .map(\.definition.feature))

        #expect(features == [.core, .achievements])
    }

    @Test("El meta-logro se consigue con 5 logros desbloqueados")
    func collectorNeedsFiveUnlocked() async throws {
        let registry = PluginRegistry()
        registry.register(FakeMilestoneProvider(name: "Muchas metas", milestones: (1...5).map {
            Milestone(id: "m_\($0)", title: "Meta", description: "", systemImage: "star", target: 1, current: 1)
        }))
        let library = await makeLibrary(registry: registry)

        let results = AchievementCatalog.evaluate(library: library, registry: registry)

        #expect(try #require(results.last).id == "o2_collector")
        #expect(try #require(results.last).isUnlocked)
    }

    @Test("Los logros en unlockedIDs siguen desbloqueados aunque la biblioteca esté vacía")
    func unlockedIDsStayUnlocked() async throws {
        let registry = PluginRegistry()
        let library = await makeLibrary(registry: registry)

        registry.register(FakeMilestoneProvider(name: "Otra", milestones: [
            Milestone(id: "x_1", title: "Meta", description: "", systemImage: "star", target: 3, current: 0),
        ]))

        let results = AchievementCatalog.evaluate(
            library: library,
            unlockedIDs: ["core_first_finished", "x_1"],
            registry: registry
        )
        let byID = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0) })

        #expect(try #require(byID["core_first_finished"]).isUnlocked)
        #expect(try #require(byID["x_1"]).isUnlocked)
        #expect(try !#require(byID["core_first_book"]).isUnlocked)
    }
}

/// O2 Logros: el plugin. Carga y guarda los desbloqueos, responde a los avisos del núcleo
/// y gestiona el filtro y el ajuste de visibilidad.
@Suite("Plugin: AchievementPlugin (O2)", .serialized)
final class AchievementPluginTests {
    static let suiteName = "BookAppTests.AchievementPlugin"
    let defaults: UserDefaults
    let config: AppConfig

    init() {
        defaults = makeDefaults(Self.suiteName)
        config = AppConfig(defaults: defaults)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    /// La biblioteca (con espía) y el plugin de logros registrados en un registro propio.
    func makePlugin(
        books: [Book] = [],
        storage: SpyAchievementStorageProvider = SpyAchievementStorageProvider()
    ) async -> (AchievementPlugin, BookListViewModel, PluginRegistry) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = AchievementPlugin(
            config: config,
            library: library,
            storageProvider: storage,
            defaults: defaults,
            registry: registry
        )
        await plugin.loadAchievements()
        registry.register(plugin)
        return (plugin, library, registry)
    }

    @Test("Carga los logros guardados y los mantiene desbloqueados aunque no haya libros")
    func loadsSavedAchievements() async {
        let saved = AchievementData(unlockedIDs: ["core_first_book", "core_first_finished"])
        let storage = SpyAchievementStorageProvider(dataToLoad: saved)

        let (plugin, _, _) = await makePlugin(books: [], storage: storage)

        #expect(plugin.data.unlockedIDs.contains("core_first_book"))
        #expect(plugin.data.unlockedIDs.contains("core_first_finished"))
        #expect(plugin.unlockedCount >= 2)
    }

    @Test("Sin fichero previo, sincroniza y guarda los logros ya cumplidos en la biblioteca")
    func startsFreshAndSyncsAlreadyMetAchievements() async {
        let storage = SpyAchievementStorageProvider(dataToLoad: nil)
        let (plugin, _, _) = await makePlugin(books: [Book(title: "Dune", status: .pendiente)], storage: storage)
        await plugin.lastSave?.value

        #expect(plugin.data.unlockedIDs.contains("core_first_book"))
        #expect(storage.savedData.last == plugin.data)
    }

    @Test("Al terminar un libro en el núcleo, desbloquea «Primera meta» y lo guarda")
    func statusChangeUnlocksAndSaves() async {
        let book = Book(title: "Dune", status: .leyendo)
        let storage = SpyAchievementStorageProvider(dataToLoad: AchievementData())
        let (plugin, library, _) = await makePlugin(books: [book], storage: storage)
        await plugin.lastSave?.value
        #expect(!plugin.data.unlockedIDs.contains("core_first_finished"))

        library.advanceStatus(id: book.id)          // Leyendo → Terminado
        await plugin.lastSave?.value

        #expect(plugin.data.unlockedIDs.contains("core_first_finished"))
        #expect(storage.savedData.last?.unlockedIDs.contains("core_first_finished") == true)
    }

    @Test("Al borrar un libro en el núcleo, un logro ya conseguido no vuelve a bloquearse")
    func deletingBookKeepsUnlockedAchievements() async {
        let book = Book(title: "Dune", status: .terminado)
        let storage = SpyAchievementStorageProvider(dataToLoad: AchievementData())
        let (plugin, library, _) = await makePlugin(books: [book], storage: storage)
        await plugin.lastSave?.value
        #expect(plugin.data.unlockedIDs.contains("core_first_finished"))

        library.removeBook(id: book.id)
        await plugin.lastSave?.value

        #expect(library.books.isEmpty)
        #expect(plugin.data.unlockedIDs.contains("core_first_finished"))
        #expect(plugin.achievements.first { $0.id == "core_first_finished" }?.isUnlocked == true)
    }

    @Test("Sincronizar sin nuevos desbloqueos no vuelve a guardar")
    func syncDoesNotSaveWhenNothingNew() async {
        let storage = SpyAchievementStorageProvider(dataToLoad: AchievementData())
        let (plugin, _, _) = await makePlugin(books: [], storage: storage)
        await plugin.lastSave?.value
        let savesBefore = storage.savedData.count

        plugin.syncUnlockedAchievements()
        await plugin.lastSave?.value

        #expect(storage.savedData.count == savesBefore)
    }

    @Test("El filtro por característica devuelve solo sus logros y los contadores cuadran")
    func filterAndCounters() async {
        let (plugin, _, _) = await makePlugin(books: [Book(title: "Dune", status: .terminado)])

        #expect(plugin.availableFeatures.contains(.core))
        #expect(plugin.totalCount == plugin.achievements.count)
        #expect(plugin.completionRatio == Double(plugin.unlockedCount) / Double(plugin.totalCount))

        plugin.selectedFeatureFilter = .core
        #expect(!plugin.filteredAchievements.isEmpty)
        #expect(plugin.filteredAchievements.allSatisfy { $0.definition.feature == .core })

        // Si el filtro apunta a una característica no disponible, enseña todos.
        plugin.selectedFeatureFilter = AchievementFeature(rawValue: "No está en el producto")
        #expect(plugin.filteredAchievements.count == plugin.achievements.count)
    }

    @Test("El ajuste «Mostrar logros e insignias» se guarda y quita la pantalla de la barra lateral")
    func settingHidesScreen() async {
        let (plugin, _, registry) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.screenTitle == "Logros")
        #expect(registry.screens().count == 1)

        plugin.showAchievements = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showAchievements") as? Bool == false)
        #expect(registry.screens().isEmpty)
    }
}
/// Doble de una característica que propone metas (`MilestoneProvider`): así las pruebas de
/// los logros no dependen de qué características lleve el producto.
final class FakeMilestoneProvider: MilestoneProvider {
    let name: String
    let milestones: [Milestone]

    init(name: String, milestones: [Milestone]) {
        self.name = name
        self.milestones = milestones
    }

    init(context: PluginContext) {
        name = "Metas (doble de prueba)"
        milestones = []
    }
}
#endif
