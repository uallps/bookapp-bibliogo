#if ColaLectura
import SwiftUI
import Observation

/// Plugin de O8 Cola de lectura. Mantiene el orden de los próximos libros en su propio
/// fichero (`reading_queue.json`), reacciona a borrados/cambios de estado (`DataPlugin`)
/// y aporta su pantalla propia en la barra lateral (`ViewPlugin`).
@Observable
final class ReadingQueuePlugin: DataPlugin, ViewPlugin {
    let name = "Cola de lectura"

    /// Orden actual de los libros en cola. Cada cambio se guarda en segundo plano.
    private(set) var data = ReadingQueueData.sample {
        didSet { save() }
    }

    @ObservationIgnored private let library: BookListViewModel
    @ObservationIgnored private let storageProvider: ReadingQueueStorageProvider
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    init(
        library: BookListViewModel,
        storageProvider: ReadingQueueStorageProvider = JSONReadingQueueStorageProvider()
    ) {
        self.library = library
        self.storageProvider = storageProvider
        Task { await loadQueue() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init(library: context.library)
    }

    /// Carga la cola guardada la primera vez que se inicia el plugin.
    func loadQueue() async {
        guard !loaded else { return }
        loaded = true
        do {
            data = try await storageProvider.loadQueue()
        } catch {
            print("No se ha cargado la cola de lectura: \(error)")
        }
    }

    /// Devuelve los libros presentes en la cola respetando su orden exacto.
    func queuedBooks(from books: [Book]) -> [Book] {
        let byID = Dictionary(uniqueKeysWithValues: books.map { ($0.id, $0) })
        return data.orderedBookIDs.compactMap { byID[$0] }
    }

    /// Primer libro de la cola.
    func nextBook(in books: [Book]) -> Book? {
        queuedBooks(from: books).first
    }

    /// Libros que se pueden añadir a la cola: los pendientes que aún no están en ella.
    /// Los que se están leyendo o ya están terminados no son «próximos libros».
    func availableBooks(from books: [Book]) -> [Book] {
        let queued = Set(data.orderedBookIDs)
        return books.filter { $0.status == .pendiente && !queued.contains($0.id) }
    }

    /// Añade un libro al final de la cola si no estaba ya incluido.
    func enqueue(_ bookID: UUID) {
        guard !data.orderedBookIDs.contains(bookID) else { return }
        data.orderedBookIDs.append(bookID)
    }

    /// Quita un libro de la cola.
    func remove(bookID: UUID) {
        guard data.orderedBookIDs.contains(bookID) else { return }
        data.orderedBookIDs.removeAll { $0 == bookID }
    }

    /// Sube una posición al libro en la cola.
    func moveUp(bookID: UUID) {
        guard let index = data.orderedBookIDs.firstIndex(of: bookID), index > 0 else { return }
        var updated = data.orderedBookIDs
        updated.swapAt(index, index - 1)
        data = ReadingQueueData(orderedBookIDs: updated)
    }

    /// Baja una posición al libro en la cola.
    func moveDown(bookID: UUID) {
        guard let index = data.orderedBookIDs.firstIndex(of: bookID),
              index < data.orderedBookIDs.count - 1 else { return }
        var updated = data.orderedBookIDs
        updated.swapAt(index, index + 1)
        data = ReadingQueueData(orderedBookIDs: updated)
    }

    // MARK: - DataPlugin

    func didDeleteBook(id: UUID) {
        remove(bookID: id)
    }

    func didChangeStatus(of book: Book, from oldStatus: ReadingStatus) {
        // Si el libro pasa a Leyendo o Terminado, sale de la cola de próximos libros.
        if book.status != .pendiente {
            remove(bookID: book.id)
        }
    }

    // MARK: - ViewPlugin

    var screenTitle: String? { "Cola de lectura" }
    var screenSystemImage: String { "list.number" }

    func bookRowView(for book: Book) -> some View { EmptyView() }
    func bookDetailView(for book: Book) -> some View { EmptyView() }
    func settingsView() -> some View { EmptyView() }
    func libraryView() -> some View { EmptyView() }

    func screenView() -> some View {
        ReadingQueueView(
            queuePlugin: self,
            books: library.books,
            onStartReading: { [weak library] bookID in
                guard let library else { return }
                if var book = library.book(id: bookID), book.status == .pendiente {
                    book.status = .leyendo
                    library.updateBook(book)
                }
            }
        )
    }

    private func save() {
        let data = data
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveQueue(data)
            } catch {
                print("No se ha guardado la cola de lectura: \(error)")
            }
        }
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension ReadingQueuePlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        return [
            Milestone(id: "o8_queue_planner", title: "Planificador",
                      description: "Prepara al menos 2 libros en tu cola de lectura.",
                      systemImage: "list.number", target: 2, current: data.orderedBookIDs.count),
        ]
    }
}

// MARK: - NextBookProvider: el siguiente de la cola, para quien sugiere qué leer

extension ReadingQueuePlugin: NextBookProvider {
    func suggestedNextBook(in books: [Book]) -> Book? {
        guard isEnabled else { return nil }
        return nextBook(in: books)
    }
}
#endif
