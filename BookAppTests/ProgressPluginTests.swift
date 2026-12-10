#if Progreso
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento del progreso (F1).
final class SpyProgressStorageProvider: ProgressStorageProvider {
    var progressToLoad: [ReadingProgress]?
    private(set) var savedLists: [[ReadingProgress]] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(progressToLoad: [ReadingProgress]? = nil) {
        self.progressToLoad = progressToLoad
    }

    func loadProgress() async throws -> [ReadingProgress] {
        guard let progressToLoad else { throw SimulatedError() }
        return progressToLoad
    }

    func saveProgress(_ progress: [ReadingProgress]) async throws {
        savedLists.append(progress)
    }
}

/// F1 Progreso: el modelo. Lógica pura.
@Suite("Progreso: ReadingProgress")
struct ReadingProgressTests {

    @Test("Porcentaje leído")
    func percentage() {
        // (páginas totales, página actual, porcentaje esperado)
        let cases = [
            (456, 120, 26),     // 120 * 100 / 456 = 26,3 → 26
            (100, 100, 100),
            (100, 0, 0),
            (100, 150, 100),    // pasar del total no da más del 100 %
            (0, 10, 0),         // sin total no hay porcentaje
        ]
        for (totalPages, currentPage, expected) in cases {
            let progress = ReadingProgress(bookID: UUID(), totalPages: totalPages, currentPage: currentPage)

            #expect(progress.percentage == expected, "\(currentPage) de \(totalPages)")
        }
    }
}

/// F1 Progreso: el plugin. Guarda las páginas de cada libro, las borra con el libro y
/// las ofrece a otras características (`PageProvider`).
@Suite("Plugin: ProgressPlugin (F1)", .serialized)
final class ProgressPluginTests {
    static let suiteName = "BookAppTests.ProgressPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    func makePlugin(storage: SpyProgressStorageProvider = SpyProgressStorageProvider()) async -> ProgressPlugin {
        let plugin = ProgressPlugin(storageProvider: storage, defaults: defaults)
        await plugin.loadProgress()
        return plugin
    }

    @Test("Sin fichero, empieza con el progreso de ejemplo (el de un libro de ejemplo del Core)")
    func startsWithSample() async {
        let plugin = await makePlugin()

        #expect(plugin.progress == ProgressPlugin.sample)
        #expect(plugin.progress(for: BookListViewModel.junco.id)?.totalPages == 456)
    }

    @Test("Carga el progreso guardado")
    func loadsSaved() async {
        let saved = [ReadingProgress(bookID: UUID(), totalPages: 300, currentPage: 42)]

        let plugin = await makePlugin(storage: SpyProgressStorageProvider(progressToLoad: saved))

        #expect(plugin.progress == saved)
    }

    @Test("El progreso de un libro se añade la primera vez y después se sustituye, y se guarda")
    func updateAddsThenReplaces() async {
        let storage = SpyProgressStorageProvider(progressToLoad: [])
        let plugin = await makePlugin(storage: storage)
        let bookID = UUID()

        plugin.updateProgress(ReadingProgress(bookID: bookID, totalPages: 600, currentPage: 10))
        plugin.updateProgress(ReadingProgress(bookID: bookID, totalPages: 600, currentPage: 150))
        await plugin.lastSave?.value

        #expect(plugin.progress == [ReadingProgress(bookID: bookID, totalPages: 600, currentPage: 150)])
        #expect(storage.savedLists.last == plugin.progress)
    }

    @Test("Al borrar un libro, el núcleo avisa y el plugin borra su progreso")
    func deletingABookRemovesItsProgress() async {
        let kept = Book(title: "Se queda")
        let removed = Book(title: "Se borra")
        let plugin = await makePlugin(storage: SpyProgressStorageProvider(progressToLoad: [
            ReadingProgress(bookID: kept.id, totalPages: 100, currentPage: 10),
            ReadingProgress(bookID: removed.id, totalPages: 100, currentPage: 20),
        ]))
        let registry = PluginRegistry()
        registry.register(plugin)
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [kept, removed]), registry: registry)

        viewModel.removeBook(id: removed.id)

        #expect(plugin.progress(for: removed.id) == nil)
        #expect(plugin.progress(for: kept.id) != nil)
    }

    @Test("Ofrece las páginas a otras características solo con un total válido")
    func pageProvider() async {
        let plugin = await makePlugin(storage: SpyProgressStorageProvider(progressToLoad: []))
        let provider: any PageProvider = plugin
        let withTotal = UUID()
        let withoutTotal = UUID()

        provider.setPages(current: 150, total: 600, for: withTotal)
        provider.setPages(current: 5, total: 0, for: withoutTotal)

        #expect(provider.pages(for: withTotal)?.current == 150)
        #expect(provider.pages(for: withTotal)?.total == 600)
        #expect(provider.pages(for: withoutTotal) == nil)
        #expect(provider.pages(for: UUID()) == nil)
    }

    @Test("El registro lo encuentra como PageProvider sin nombrarlo")
    func foundByContract() async {
        let plugin = await makePlugin()
        let registry = PluginRegistry()
        registry.register(plugin)

        #expect(registry.provider(PageProvider.self) === plugin)
        #expect(registry.provider(RatingProvider.self) == nil)
    }

    @Test("El ajuste «Mostrar progreso de lectura» apaga sus vistas y sus metas, y se conserva")
    func setting() async {
        let plugin = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.milestones.map(\.id) == ["f1_first_progress", "f1_500_pages"])

        plugin.showProgress = false

        #expect(!plugin.isEnabled)
        #expect(plugin.milestones.isEmpty)
        #expect(await makePlugin().showProgress == false)
    }
}
#endif
