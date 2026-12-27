#if Autores
import Foundation
import SwiftUI
import Testing
@testable import BookApp

/// Espía del almacenamiento de las fichas de autor (O5).
final class SpyAuthorStorageProvider: AuthorStorageProvider {
    var dataToLoad: AuthorData?
    private(set) var savedData: [AuthorData] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(dataToLoad: AuthorData? = nil) {
        self.dataToLoad = dataToLoad
    }

    func loadAuthors() async throws -> AuthorData {
        guard let dataToLoad else { throw SimulatedError() }
        return dataToLoad
    }

    func saveAuthors(_ data: AuthorData) async throws {
        savedData.append(data)
    }
}

/// O5 Autores: la ficha y los autores de la biblioteca. Lógica pura: libros de entrada.
@Suite("Autores: AuthorProfile y AuthorSummary")
struct AuthorModelTests {

    @Test("La clave del autor no distingue mayúsculas ni espacios sobrantes")
    func keyNormalization() {
        #expect(AuthorProfile.key(for: "  frank   HERBERT ") == "frank herbert")
        #expect(AuthorProfile.key(for: "Frank Herbert") == AuthorProfile.key(for: "frank herbert"))
        #expect(AuthorProfile.tidy("  Frank   Herbert ") == "Frank Herbert")
        #expect(AuthorProfile.key(for: "   ").isEmpty)
    }

    @Test("Una ficha solo tiene algo que enseñar si tiene algún dato")
    func hasInfo() {
        #expect(!AuthorProfile(name: "Frank Herbert").hasInfo)
        #expect(!AuthorProfile(name: "Frank Herbert", nationality: "").hasInfo)
        #expect(AuthorProfile(name: "Frank Herbert", nationality: "Estadounidense").hasInfo)
        #expect(AuthorProfile(name: "Frank Herbert", birthYear: 1920).hasInfo)
        #expect(AuthorProfile(name: "Frank Herbert", notes: "Autor de Dune").hasInfo)
    }

    @Test("Agrupa los libros por autor, en orden alfabético; los libros sin autor no cuentan")
    func groupsBooksByAuthor() {
        let dune = Book(title: "Dune", author: "Frank Herbert")
        let mesias = Book(title: "El mesías de Dune", author: "  frank HERBERT ")
        let klara = Book(title: "Klara y el Sol", author: "Kazuo Ishiguro")
        let anonimo = Book(title: "Lazarillo de Tormes")
        let vacio = Book(title: "Sin autor", author: "   ")

        let authors = AuthorSummary.authors(in: [klara, dune, anonimo, mesias, vacio],
                                            profiles: AuthorData()) { _ in nil }

        #expect(authors.map(\.name) == ["Frank Herbert", "Kazuo Ishiguro"])
        #expect(authors[0].books.map(\.title) == ["Dune", "El mesías de Dune"])
        #expect(authors[0].booksText == "2 libros")
        #expect(authors[1].booksText == "1 libro")
    }

    @Test("Si el autor tiene ficha, se usa el nombre de la ficha")
    func nameFromProfile() {
        let book = Book(title: "Dune", author: "frank herbert")
        let profiles = AuthorData(profiles: [AuthorProfile(name: "Frank Herbert")])

        let authors = AuthorSummary.authors(in: [book], profiles: profiles) { _ in nil }

        #expect(authors.map(\.name) == ["Frank Herbert"])
    }

    @Test("La valoración del autor es la media de sus libros valorados (F4)")
    func averageRating() {
        let dune = Book(title: "Dune", author: "Frank Herbert")
        let mesias = Book(title: "El mesías de Dune", author: "Frank Herbert")
        let hijos = Book(title: "Hijos de Dune", author: "Frank Herbert")
        let ratings: [UUID: Double] = [dune.id: 4, mesias.id: 5]

        let author = AuthorSummary.authors(in: [dune, mesias, hijos], profiles: AuthorData()) { ratings[$0] }[0]

        #expect(author.averageRating == 4.5)
        #expect(author.infoText == "3 libros · 4.5 ★")
    }

    @Test("Sin valoraciones, no hay media y el texto solo dice los libros")
    func noRating() {
        let author = AuthorSummary.authors(in: [Book(title: "Dune", author: "Frank Herbert")],
                                           profiles: AuthorData()) { _ in nil }[0]

        #expect(author.averageRating == nil)
        #expect(author.infoText == "1 libro")
    }
}

/// O5 Autores: el plugin, con una biblioteca con un espía y su propio registro.
@Suite("Plugin: AuthorPlugin (O5)", .serialized)
final class AuthorPluginTests {
    static let suiteName = "BookAppTests.AuthorPlugin"
    let defaults: UserDefaults
    let config: AppConfig

    init() {
        defaults = makeDefaults(Self.suiteName)
        config = AppConfig(defaults: defaults)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    let dune = Book(title: "Dune", author: "Frank Herbert")
    let mesias = Book(title: "El mesías de Dune", author: "Frank Herbert")
    let klara = Book(title: "Klara y el Sol", author: "Kazuo Ishiguro")

    /// La biblioteca (con un espía) y el plugin registrado en su registro, como en la app.
    func makePlugin(books: [Book]? = nil,
                    storage: SpyAuthorStorageProvider = SpyAuthorStorageProvider())
        async -> (AuthorPlugin, BookListViewModel, PluginRegistry) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books ?? [dune, mesias, klara]),
                                          registry: registry)
        let plugin = AuthorPlugin(config: config, library: library, storageProvider: storage, defaults: defaults,
                                  registry: registry)
        await plugin.loadAuthors()
        registry.register(plugin)
        return (plugin, library, registry)
    }

    @Test("Sin fichero, no hay ninguna ficha")
    func startsWithoutProfiles() async {
        let (plugin, _, _) = await makePlugin()

        #expect(plugin.data.profiles.isEmpty)
        #expect(plugin.profile(for: dune) == nil)
    }

    @Test("Carga las fichas guardadas y las enlaza con los libros por el nombre")
    func loadsSavedProfiles() async {
        let saved = AuthorData(profiles: [AuthorProfile(name: "Frank Herbert", nationality: "Estadounidense", birthYear: 1920)])
        let book = Book(title: "Dune", author: "  frank HERBERT")

        let (plugin, _, _) = await makePlugin(books: [book], storage: SpyAuthorStorageProvider(dataToLoad: saved))

        #expect(plugin.profile(for: book)?.nationality == "Estadounidense")
        #expect(plugin.profile(for: book)?.birthYear == 1920)
        #expect(plugin.profile(for: Book(title: "Sin autor")) == nil)
    }

    @Test("Los autores salen de los libros de la biblioteca")
    func authorsFromLibrary() async {
        let (plugin, _, _) = await makePlugin()

        #expect(plugin.authors.map(\.name) == ["Frank Herbert", "Kazuo Ishiguro"])
        #expect(plugin.author(key: "frank herbert")?.books.count == 2)
        #expect(plugin.author(key: "nadie") == nil)
    }

    @Test("La valoración del autor usa las de quien guarde las valoraciones (RatingProvider)")
    func ratingFromProvider() async throws {
        let (plugin, _, registry) = await makePlugin()
        // Un doble de quien guarda las valoraciones: el plugin de autores no sabe quién es.
        registry.register(FakeRatingProvider(averages: [dune.id: 4, mesias.id: 5]))

        let herbert = try #require(plugin.author(key: "frank herbert"))

        #expect(herbert.averageRating == 4.5)
    }

    @Test("Editar la ficha la crea la primera vez y la cambia después, sin duplicarla")
    func updateProfileCreatesAndChanges() async throws {
        let (plugin, _, _) = await makePlugin()
        let herbert = try #require(plugin.author(key: "frank herbert"))

        plugin.updateProfile(of: herbert) { $0.nationality = "Estadounidense" }
        plugin.updateProfile(of: herbert) { $0.birthYear = 1920 }

        #expect(plugin.data.profiles.count == 1)
        #expect(plugin.profile(for: dune) == AuthorProfile(name: "Frank Herbert", nationality: "Estadounidense", birthYear: 1920))
    }

    @Test("Los campos del formulario: la nacionalidad vacía se quita y el año solo guarda cifras")
    func bindings() async throws {
        let (plugin, _, _) = await makePlugin()
        let herbert = try #require(plugin.author(key: "frank herbert"))

        plugin.birthYearBinding(for: herbert).wrappedValue = "19a20xx55"
        plugin.nationalityBinding(for: herbert).wrappedValue = "Estadounidense"
        plugin.notesBinding(for: herbert).wrappedValue = "Autor de Dune"

        #expect(plugin.profile(forKey: herbert.key)?.birthYear == 1920)
        #expect(plugin.birthYearBinding(for: herbert).wrappedValue == "1920")
        #expect(plugin.notesBinding(for: herbert).wrappedValue == "Autor de Dune")

        plugin.nationalityBinding(for: herbert).wrappedValue = "   "
        #expect(plugin.profile(forKey: herbert.key)?.nationality == nil)
    }

    @Test("Cada cambio de la ficha se guarda")
    func changesAreSaved() async throws {
        let storage = SpyAuthorStorageProvider()
        let (plugin, _, _) = await makePlugin(storage: storage)
        let herbert = try #require(plugin.author(key: "frank herbert"))

        plugin.updateProfile(of: herbert) { $0.notes = "Autor de Dune" }
        await plugin.lastSave?.value

        #expect(storage.savedData.last?.profiles == plugin.data.profiles)
        #expect(storage.savedData.last?.profiles.first?.notes == "Autor de Dune")
    }

    // MARK: - Filtro de la biblioteca

    @Test("El filtro enseña solo los libros del autor elegido, y se puede quitar")
    func filterByAuthor() async throws {
        let (plugin, library, registry) = await makePlugin()
        let herbert = try #require(plugin.author(key: "frank herbert"))

        plugin.showInLibrary(herbert)

        #expect(plugin.activeFilter?.key == herbert.key)
        #expect(registry.filteredBooks(library.books).map(\.title) == ["Dune", "El mesías de Dune"])

        plugin.clearFilter()
        #expect(registry.filteredBooks(library.books).count == 3)
    }

    // MARK: - Avisos del núcleo

    @Test("Al borrar el último libro de un autor, deja de salir y el filtro deja de aplicarse, pero la ficha se conserva")
    func deletingLastBookKeepsProfile() async throws {
        let (plugin, library, _) = await makePlugin()
        let ishiguro = try #require(plugin.author(key: "kazuo ishiguro"))
        plugin.updateProfile(of: ishiguro) { $0.nationality = "Británico" }
        plugin.showInLibrary(ishiguro)

        library.removeBook(id: klara.id)

        #expect(plugin.authors.map(\.name) == ["Frank Herbert"])
        #expect(plugin.activeFilter == nil)
        #expect(plugin.filterBooks(library.books).count == 2)
        #expect(plugin.profile(forKey: "kazuo ishiguro")?.nationality == "Británico")
    }

    @Test("Al cambiar el estado o el autor de un libro, los autores se recalculan")
    func editingBooksUpdatesAuthors() async throws {
        let (plugin, library, _) = await makePlugin()

        library.advanceStatus(id: dune.id)          // Pendiente → Leyendo
        #expect(plugin.author(key: "frank herbert")?.books.first?.status == .leyendo)

        var edited = mesias
        edited.author = "Kazuo Ishiguro"
        library.updateBook(edited)

        #expect(plugin.author(key: "frank herbert")?.books.map(\.title) == ["Dune"])
        #expect(plugin.author(key: "kazuo ishiguro")?.books.count == 2)
    }

    // MARK: - Ajustes

    @Test("El ajuste «Mostrar fichas de autor» se guarda, quita la pantalla y deja de filtrar")
    func settingHidesPlugin() async throws {
        let (plugin, library, registry) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(registry.screens().map(\.title) == ["Autores"])
        plugin.showInLibrary(try #require(plugin.author(key: "kazuo ishiguro")))

        plugin.showProfiles = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showAuthorProfiles") as? Bool == false)
        #expect(registry.screens().isEmpty)
        #expect(registry.filteredBooks(library.books).count == 3)
    }

    @Test("Con los autores ocultos en el núcleo (AppConfig), el plugin también se apaga")
    func coreSettingHidesPlugin() async {
        let (plugin, _, _) = await makePlugin()

        config.showAuthors = false
        #expect(!plugin.isEnabled)

        config.showAuthors = true
        #expect(plugin.isEnabled)
    }

    @Test("El ajuste guardado se lee al crear el plugin")
    func settingIsRestored() async {
        defaults.set(false, forKey: "showAuthorProfiles")

        let (plugin, _, _) = await makePlugin()

        #expect(!plugin.showProfiles)
    }
}
#endif
