import Foundation
import Testing
@testable import BookApp

/// Pruebas del ViewModel. No hay vistas ni disco: se le pasa un espía en lugar del
/// almacenamiento de verdad y un registro propio en lugar del compartido.
@Suite("ViewModel: BookListViewModel")
struct BookListViewModelTests {

    // MARK: - Cargar

    @Test("Al cargar, los libros guardados sustituyen a los de ejemplo")
    func loadReplacesExamples() async {
        let saved = [Book(title: "A"), Book(title: "B", author: "Autora", status: .terminado)]

        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: saved))

        #expect(viewModel.books == saved)
    }

    @Test("Si falla la carga, se quedan los libros de ejemplo")
    func failedLoadKeepsExamples() async {
        let storage = SpyStorageProvider()
        storage.failsOnLoad = true

        let viewModel = await makeViewModel(storage: storage)

        #expect(viewModel.books.map(\.title) == ["Dune", "El infinito en un junco", "Klara y el Sol"])
    }

    @Test("Los libros de ejemplo tienen siempre el mismo id (sus datos los encuentran al volver a abrir)")
    func exampleIDsAreStable() async {
        let failing = SpyStorageProvider()
        failing.failsOnLoad = true

        let first = await makeViewModel(storage: failing)
        let second = await makeViewModel(storage: failing)

        #expect(first.books.map(\.id) == second.books.map(\.id))
    }

    @Test("Solo carga la primera vez")
    func loadsOnlyOnce() async {
        let storage = SpyStorageProvider(booksToLoad: [Book(title: "Primera carga")])
        let viewModel = await makeViewModel(storage: storage)

        storage.booksToLoad = [Book(title: "Segunda carga")]
        await viewModel.loadBooks()

        #expect(viewModel.books.map(\.title) == ["Primera carga"])
    }

    // MARK: - Cambiar la lista

    @Test("Añadir pone un libro nuevo, pendiente, al final")
    func addAppendsBook() async {
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [Book(title: "A")]))

        viewModel.addBook()

        #expect(viewModel.books.count == 2)
        #expect(viewModel.books.last?.title == "Libro nuevo")
        #expect(viewModel.books.last?.status == .pendiente)
    }

    @Test("Pulsar el estado varias veces da la vuelta a los tres estados", arguments: [
        (1, ReadingStatus.leyendo), (2, .terminado), (3, .pendiente), (4, .leyendo),
    ])
    func advanceStatusCycles(times: Int, expected: ReadingStatus) async {
        let book = Book(title: "Ciclo")
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]))

        for _ in 0..<times {
            viewModel.advanceStatus(id: book.id)
        }

        #expect(viewModel.book(id: book.id)?.status == expected)
    }

    @Test("Editar un libro cambia ese y no los demás")
    func updateChangesOnlyThatBook() async {
        let first = Book(title: "Primero")
        let second = Book(title: "Segundo")
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [first, second]))

        var edited = first
        edited.title = "Primero editado"
        edited.author = "Autor"
        viewModel.updateBook(edited)

        #expect(viewModel.books == [edited, second])
    }

    @Test("El título nunca se queda vacío: un título en blanco no se guarda", arguments: ["", "   ", "\n"])
    func blankTitleIsRejected(title: String) async {
        let book = Book(title: "Con título")
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]))

        var edited = book
        edited.title = title
        viewModel.updateBook(edited)

        #expect(viewModel.book(id: book.id)?.title == "Con título")
    }

    @Test("Borrar quita el libro (sus datos los borra cada plugin al recibir el aviso)")
    func removeDeletesBook() async {
        let kept = Book(title: "Se queda")
        let removed = Book(title: "Se borra")
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [kept, removed]))

        viewModel.removeBook(id: removed.id)

        #expect(viewModel.books == [kept])
        #expect(viewModel.book(id: removed.id) == nil)
    }

    @Test("Con un id que no existe, nada cambia")
    func unknownIDChangesNothing() async {
        let books = [Book(title: "Único")]
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books))
        let unknown = UUID()

        viewModel.advanceStatus(id: unknown)
        viewModel.updateBook(Book(id: unknown, title: "No está"))
        viewModel.removeBook(id: unknown)

        #expect(viewModel.books == books)
    }

    // MARK: - Persistencia (XOR: JSON o SwiftData)

    @Test("Al cambiar de almacenamiento carga los libros de ese y guarda allí lo siguiente")
    func switchingStorage() async {
        let first = SpyStorageProvider(booksToLoad: [Book(title: "En el primero")])
        let second = SpyStorageProvider(booksToLoad: [Book(title: "En el segundo")])
        let viewModel = await makeViewModel(storage: first)

        await viewModel.useStorage(second)
        viewModel.addBook()
        await viewModel.lastSave?.value

        #expect(viewModel.books.map(\.title) == ["En el segundo", "Libro nuevo"])
        #expect(second.savedBooks.last?.map(\.title) == ["En el segundo", "Libro nuevo"])
        #expect(first.savedBooks.allSatisfy { $0.map(\.title) == ["En el primero"] })
    }

    // MARK: - Guardar

    @Test("Cada cambio de la lista se guarda")
    func changesAreSaved() async {
        let storage = SpyStorageProvider()
        let viewModel = await makeViewModel(storage: storage)

        viewModel.addBook()
        // El guardado es asíncrono: esperamos a que termine antes de mirar el espía.
        await viewModel.lastSave?.value

        #expect(storage.savedBooks.last == viewModel.books)
    }

    @Test("Los guardados llegan en el orden de los cambios")
    func savesKeepOrder() async {
        let storage = SpyStorageProvider()
        let viewModel = await makeViewModel(storage: storage)
        // Al cargar ya se ha guardado una vez: se cuentan solo los guardados de después.
        await viewModel.lastSave?.value
        let before = storage.savedBooks.count

        viewModel.addBook()
        viewModel.addBook()
        viewModel.addBook()
        await viewModel.lastSave?.value

        #expect(storage.savedBooks.dropFirst(before).map(\.count) == [1, 2, 3])
    }

    // MARK: - Avisos a los plugins (observador)

    @Test("Al borrar, avisa a los plugins de datos antes y después")
    func removeNotifiesPlugins() async {
        let book = Book(title: "Con aviso")
        let registry = PluginRegistry()
        let plugin = SpyDataPlugin()
        registry.register(plugin)
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]), registry: registry)

        viewModel.removeBook(id: book.id)

        #expect(plugin.events == ["antes de borrar «Con aviso»", "después de borrar"])
    }

    @Test("Al cambiar de estado (con el botón o en el detalle), avisa a los plugins")
    func statusChangeNotifiesPlugins() async {
        let book = Book(title: "Dune")
        let registry = PluginRegistry()
        let plugin = SpyDataPlugin()
        registry.register(plugin)
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]), registry: registry)

        viewModel.advanceStatus(id: book.id)
        var edited = viewModel.book(id: book.id)!
        edited.status = .terminado
        viewModel.updateBook(edited)

        #expect(plugin.events == ["«Dune»: Pendiente → Leyendo", "«Dune»: Leyendo → Terminado"])
    }

    @Test("Editar sin cambiar el estado no avisa a los plugins")
    func editWithoutStatusChangeDoesNotNotify() async {
        let book = Book(title: "Dune")
        let registry = PluginRegistry()
        let plugin = SpyDataPlugin()
        registry.register(plugin)
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]), registry: registry)

        var edited = book
        edited.author = "Frank Herbert"
        viewModel.updateBook(edited)

        #expect(plugin.events.isEmpty)
    }

    @Test("Registrar dos veces el mismo plugin no duplica los avisos")
    func registeringTwiceDoesNotDuplicate() async {
        let book = Book(title: "Uno")
        let registry = PluginRegistry()
        let plugin = SpyDataPlugin()
        registry.register(plugin)
        registry.register(plugin)
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]), registry: registry)

        viewModel.removeBook(id: book.id)

        #expect(plugin.events.count == 2)
    }
}
