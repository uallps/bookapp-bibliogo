#if Categorias
import Foundation
import Testing
@testable import BookApp

/// Pruebas de F3 Categorías: sus datos, el filtro de la biblioteca, lo que ofrece a otras
/// características (`CategoryProvider`) y cómo responde cuando el núcleo borra un libro.
@Suite("Plugin: CategoryPlugin (F3)", .serialized)
final class CategoryPluginTests {
    static let suiteName = "BookAppTests.CategoryPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    /// Crea el plugin con un espía y espera a que cargue sus datos.
    func makePlugin(storage: SpyCategoryStorageProvider = SpyCategoryStorageProvider()) async -> CategoryPlugin {
        let plugin = CategoryPlugin(storageProvider: storage, defaults: defaults)
        await plugin.loadCategories()
        return plugin
    }

    @Test("Sin fichero, empieza con las categorías de partida")
    func startsWithSampleCategories() async {
        let plugin = await makePlugin()

        #expect(plugin.categories.map(\.name) == ["Novela", "Ciencia ficción", "Ensayo"])
    }

    @Test("Carga las categorías guardadas")
    func loadsSavedCategories() async {
        let poesia = Category(name: "Poesía")
        let bookID = UUID()
        let saved = CategoryData(categories: [poesia], links: [BookCategory(bookID: bookID, categoryID: poesia.id)])

        let plugin = await makePlugin(storage: SpyCategoryStorageProvider(dataToLoad: saved))

        #expect(plugin.categories(for: bookID).map(\.name) == ["Poesía"])
    }

    @Test("Crear una categoría: sin repetir nombres (sin distinguir mayúsculas) ni nombres vacíos")
    func addCategory() async {
        let plugin = await makePlugin()

        let poesia = plugin.addCategory(named: "  Poesía ")
        let again = plugin.addCategory(named: "POESÍA")
        let empty = plugin.addCategory(named: "   ")

        #expect(poesia != nil)
        #expect(again == poesia)
        #expect(empty == nil)
        #expect(plugin.categories.filter { $0.name == "Poesía" }.count == 1)
    }

    @Test("Poner y quitar una categoría a un libro")
    func setCategory() async throws {
        let plugin = await makePlugin()
        let bookID = UUID()
        let novela = try #require(plugin.categories.first)

        plugin.setCategory(novela.id, selected: true, for: bookID)
        plugin.setCategory(novela.id, selected: true, for: bookID)     // dos veces: un solo enlace
        #expect(plugin.categoryIDs(for: bookID) == [novela.id])
        #expect(plugin.data.links.count == 1)

        plugin.setCategory(novela.id, selected: false, for: bookID)
        #expect(plugin.categories(for: bookID).isEmpty)
    }

    @Test("Borrar una categoría quita también sus enlaces")
    func removeCategoryRemovesLinks() async throws {
        let plugin = await makePlugin()
        let bookID = UUID()
        let novela = try #require(plugin.categories.first)
        plugin.setCategory(novela.id, selected: true, for: bookID)

        plugin.removeCategory(id: novela.id)

        #expect(!plugin.categories.contains(novela))
        #expect(plugin.data.links.isEmpty)
    }

    @Test("Al borrar un libro, el núcleo avisa y el plugin borra sus categorías")
    func deletingABookRemovesItsLinks() async throws {
        let plugin = await makePlugin()
        let registry = PluginRegistry()
        registry.register(plugin)
        let kept = Book(title: "Se queda")
        let removed = Book(title: "Se borra")
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [kept, removed]), registry: registry)
        let novela = try #require(plugin.categories.first)
        plugin.setCategory(novela.id, selected: true, for: kept.id)
        plugin.setCategory(novela.id, selected: true, for: removed.id)

        viewModel.removeBook(id: removed.id)

        #expect(plugin.bookIDs(in: novela.id) == [kept.id])
    }

    @Test("Cada cambio se guarda")
    func changesAreSaved() async {
        let storage = SpyCategoryStorageProvider()
        let plugin = await makePlugin(storage: storage)

        plugin.addCategory(named: "Poesía")
        await plugin.lastSave?.value

        #expect(storage.savedData.last == plugin.data)
    }

    // MARK: - Filtro de la biblioteca

    @Test("El filtro enseña solo los libros de la categoría elegida")
    func filterByCategory() async throws {
        let plugin = await makePlugin()
        let dune = Book(title: "Dune")
        let junco = Book(title: "El infinito en un junco")
        let ensayo = try #require(plugin.categories.first { $0.name == "Ensayo" })
        plugin.setCategory(ensayo.id, selected: true, for: junco.id)

        plugin.filterSelection = ensayo.id.uuidString

        #expect(plugin.filterBooks([dune, junco]) == [junco])
    }

    @Test("Con «Todas», o con una categoría que ya no existe, se ven todos los libros",
          arguments: ["todas", UUID().uuidString])       // "todas" es CategoryFilter.all
    func filterShowsEverything(selection: String) async {
        let plugin = await makePlugin()
        let books = [Book(title: "A"), Book(title: "B")]

        plugin.filterSelection = selection

        #expect(plugin.filterBooks(books) == books)
    }

    @Test("El ajuste «Mostrar categorías» enciende y apaga el plugin, y se conserva")
    func settingEnablesPlugin() async {
        let plugin = await makePlugin()
        #expect(plugin.isEnabled)

        plugin.showCategories = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showCategories") as? Bool == false)
        #expect(await makePlugin().showCategories == false)
    }

    // MARK: - CategoryProvider: lo que ofrece a otras características

    @Test("Ofrece los nombres de las categorías de un libro y asigna por nombre")
    func categoryProvider() async {
        let plugin = await makePlugin()
        let provider: any CategoryProvider = plugin
        let bookID = UUID()

        provider.assignCategory(named: "Novela", to: bookID)      // ya existe: se reutiliza
        provider.assignCategory(named: "Poesía", to: bookID)      // no existe: se crea

        #expect(provider.categoryNames(for: bookID).sorted() == ["Novela", "Poesía"])
        #expect(plugin.categories.filter { $0.name == "Novela" }.count == 1)
    }

    @Test("Propone sus metas a los logros mientras está encendido")
    func milestones() async throws {
        let plugin = await makePlugin()
        let novela = try #require(plugin.categories.first)
        plugin.setCategory(novela.id, selected: true, for: UUID())

        #expect(plugin.milestones.map(\.id) == ["f3_categorized_books", "f3_three_categories"])
        #expect(plugin.milestones.map(\.current) == [1, 3])

        plugin.showCategories = false
        #expect(plugin.milestones.isEmpty)
    }
}
#endif
