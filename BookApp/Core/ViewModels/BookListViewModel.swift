import Foundation
import Observation

/// Core: responsable del listado de libros y de modificar su estado.
/// Las vistas solo dibujan y avisan de las acciones: todo cambio pasa por aquí.
///
/// Solo conoce los libros. Los datos de cada característica (progreso, notas,
/// valoraciones, categorías...) los guarda su plugin, enlazados por el id del libro;
/// el ViewModel les avisa por el registro (patrón observador) de lo que pasa.
@Observable
final class BookListViewModel {
    /// Libros de ejemplo, para la primera vez que se abre la app.
    /// Llevan un id fijo: mientras no se toca la lista no se escribe books.json, y con un
    /// id nuevo en cada arranque los datos guardados aparte (progreso, valoraciones,
    /// categorías...) dejarían de encontrar su libro al volver a abrir la app.
    /// Los plugins usan estos mismos ids para sus datos de ejemplo.
    static let dune = Book(id: UUID(uuidString: "6B1D2C4E-0001-4B00-8000-B00C0000D0E1")!,
                           title: "Dune", author: "Frank Herbert")
    static let junco = Book(id: UUID(uuidString: "6B1D2C4E-0002-4B00-8000-B00C0000D0E2")!,
                           title: "El infinito en un junco", author: "Irene Vallejo", status: .leyendo)
    static let klara = Book(id: UUID(uuidString: "6B1D2C4E-0003-4B00-8000-B00C0000D0E3")!,
                           title: "Klara y el Sol", author: "Kazuo Ishiguro", status: .terminado)

    /// Cada cambio en la lista (cambiar estado, añadir, borrar o editar en el detalle) se guarda.
    var books: [Book] = [BookListViewModel.dune, BookListViewModel.junco, BookListViewModel.klara] {
        didSet { save() }
    }

    @ObservationIgnored private var storageProvider: StorageProvider
    /// El registro al que avisa de los cambios (observador). En la app, el compartido;
    /// en las pruebas, uno propio para cada prueba.
    @ObservationIgnored private let registry: PluginRegistry
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado. Cada guardado espera al anterior, así que esperar a
    /// este es esperar a todos: las pruebas lo usan antes de mirar qué se ha guardado.
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    /// Por defecto guarda en JSON y avisa al registro compartido; en las pruebas se le
    /// pasa un espía (o un MockStorageProvider) y un registro propio.
    init(storageProvider: StorageProvider = JSONStorageProvider(), registry: PluginRegistry = .shared) {
        self.storageProvider = storageProvider
        self.registry = registry
        Task { await loadBooks() }
    }

    /// Carga los libros guardados, solo la primera vez que se llama.
    /// Si aún no hay fichero, se quedan los libros de ejemplo.
    func loadBooks() async {
        guard !loaded else { return }
        loaded = true
        do {
            books = try await storageProvider.loadBooks()
        } catch {
            print("No se han cargado libros: \(error)")
        }
    }
    /// Cambia dónde se guardan los libros (el XOR de persistencia, desde Ajustes) y carga
    /// los que haya allí. Cada almacenamiento tiene sus libros: no se copian de uno a otro.
    func useStorage(_ provider: StorageProvider) async {
        await lastSave?.value        // termina de guardar en el anterior
        storageProvider = provider
        loaded = false
        await loadBooks()
    }

    /// Pasa el libro al estado siguiente: Pendiente → Leyendo → Terminado → Pendiente.
    func advanceStatus(id: UUID) {
        guard let index = books.firstIndex(where: { $0.id == id }) else { return }
        let oldStatus = books[index].status
        books[index].status = oldStatus.next
        registry.notifyStatusChanged(of: books[index], from: oldStatus)
    }

    func addBook() {
        books.append(Book(title: "Libro nuevo"))
    }

    /// Borra un libro. Sus datos (progreso, notas, valoraciones...) los borra cada plugin
    /// al recibir el aviso del registro: el ViewModel no sabe qué plugins hay.
    func removeBook(id: UUID) {
        guard let book = book(id: id) else { return }
        registry.notifyBookWillBeDeleted(book)
        books.removeAll { $0.id == id }
        registry.notifyBookDidDelete(id: id)
    }

    /// El libro con ese id, si sigue en la lista.
    func book(id: UUID) -> Book? {
        books.first { $0.id == id }
    }

    /// Sustituye el libro que tiene el mismo id (la usa el detalle al editar).
    /// Core: el título nunca queda vacío; si cambia el estado, avisa a los plugins.
    func updateBook(_ book: Book) {
        guard let index = books.firstIndex(where: { $0.id == book.id }) else { return }
        guard !book.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let oldStatus = books[index].status
        books[index] = book
        if oldStatus != book.status {
            registry.notifyStatusChanged(of: book, from: oldStatus)
        }
    }

    // MARK: - Guardado en segundo plano

    /// Guarda la lista completa en segundo plano. Aquí `Task` es la tarea asíncrona
    /// de Swift; en TaskApp hay que escribir `_Concurrency.Task` porque su modelo
    /// se llama igual, pero en BookApp no hay ese choque de nombres.
    ///
    /// Cada guardado espera al anterior (`previous`): los ficheros se escriben en el
    /// orden de los cambios y `lastSave` sirve para esperarlos todos.
    private func save() {
        let books = books
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveBooks(books: books)
            } catch {
                print("No se han guardado los libros: \(error)")
            }
        }
    }
}
