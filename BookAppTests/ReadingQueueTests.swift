#if ColaLectura
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de la cola de lectura (O8).
final class SpyReadingQueueStorageProvider: ReadingQueueStorageProvider {
    var dataToLoad: ReadingQueueData?
    private(set) var savedQueues: [ReadingQueueData] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(dataToLoad: ReadingQueueData? = nil) {
        self.dataToLoad = dataToLoad
    }

    func loadQueue() async throws -> ReadingQueueData {
        guard let dataToLoad else { throw SimulatedError() }
        return dataToLoad
    }

    func saveQueue(_ data: ReadingQueueData) async throws {
        savedQueues.append(data)
    }
}

/// O8 Cola de lectura: orden de próximos libros, guardado y avisos del núcleo.
@Suite("Plugin: ReadingQueuePlugin (O8)", .serialized)
final class ReadingQueuePluginTests {
    /// La biblioteca (con un espía) y el plugin registrado en su registro, como en la app.
    func makePlugin(
        books: [Book] = [],
        storage: SpyReadingQueueStorageProvider = SpyReadingQueueStorageProvider()
    ) async -> (ReadingQueuePlugin, BookListViewModel) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = ReadingQueuePlugin(library: library, storageProvider: storage)
        await plugin.loadQueue()
        registry.register(plugin)
        return (plugin, library)
    }

    @Test("Sin fichero previo, empieza con la cola de ejemplo")
    func startsWithSampleQueue() async {
        let (plugin, _) = await makePlugin()

        #expect(plugin.data == ReadingQueueData.sample)
    }

    @Test("Carga la cola guardada respetando el orden")
    func loadsSavedQueue() async {
        let first = Book(title: "Dune")
        let second = Book(title: "Fundación")
        let saved = ReadingQueueData(orderedBookIDs: [second.id, first.id])

        let (plugin, _) = await makePlugin(
            books: [first, second],
            storage: SpyReadingQueueStorageProvider(dataToLoad: saved)
        )

        #expect(plugin.data == saved)
        #expect(plugin.queuedBooks(from: [first, second]).map(\.title) == ["Fundación", "Dune"])
    }

    @Test("Devuelve los libros en cola en su orden exacto y el próximo en leer")
    func queuedBooksAndNextBook() async {
        let a = Book(title: "A")
        let b = Book(title: "B")
        let orphanID = UUID()
        let saved = ReadingQueueData(orderedBookIDs: [b.id, orphanID, a.id])
        let (plugin, _) = await makePlugin(
            books: [a, b],
            storage: SpyReadingQueueStorageProvider(dataToLoad: saved)
        )

        #expect(plugin.queuedBooks(from: [a, b]).map(\.title) == ["B", "A"])
        #expect(plugin.nextBook(in: [a, b])?.id == b.id)

        let (emptyPlugin, _) = await makePlugin(
            books: [a, b],
            storage: SpyReadingQueueStorageProvider(dataToLoad: ReadingQueueData(orderedBookIDs: []))
        )
        #expect(emptyPlugin.nextBook(in: [a, b]) == nil)
    }

    @Test("Los libros disponibles son solo los pendientes que aún no están en la cola")
    func availableBooksFiltersCorrectly() async {
        let queuedPending = Book(title: "En cola", status: .pendiente)
        let freePending = Book(title: "Disponible", status: .pendiente)
        let reading = Book(title: "Leyendo", status: .leyendo)
        let finished = Book(title: "Terminado", status: .terminado)
        let all = [queuedPending, freePending, reading, finished]
        let saved = ReadingQueueData(orderedBookIDs: [queuedPending.id])

        let (plugin, _) = await makePlugin(
            books: all,
            storage: SpyReadingQueueStorageProvider(dataToLoad: saved)
        )

        #expect(plugin.availableBooks(from: all).map(\.id) == [freePending.id])
    }

    @Test("Añadir y quitar libros de la cola evita duplicados y guarda cada cambio")
    func enqueueAndRemove() async {
        let first = Book(title: "Primero")
        let second = Book(title: "Segundo")
        let storage = SpyReadingQueueStorageProvider(dataToLoad: ReadingQueueData(orderedBookIDs: []))
        let (plugin, _) = await makePlugin(books: [first, second], storage: storage)

        plugin.enqueue(first.id)
        plugin.enqueue(first.id) // duplicado: se ignora
        plugin.enqueue(second.id)
        await plugin.lastSave?.value

        #expect(plugin.data.orderedBookIDs == [first.id, second.id])
        #expect(storage.savedQueues.last == plugin.data)

        plugin.remove(bookID: first.id)
        await plugin.lastSave?.value

        #expect(plugin.data.orderedBookIDs == [second.id])
        #expect(storage.savedQueues.last == plugin.data)
    }

    @Test("Subir y bajar posiciones reordena la cola y respeta los extremos")
    func moveUpAndMoveDown() async {
        let a = Book(title: "A")
        let b = Book(title: "B")
        let c = Book(title: "C")
        let storage = SpyReadingQueueStorageProvider(dataToLoad: ReadingQueueData(orderedBookIDs: [a.id, b.id, c.id]))
        let (plugin, _) = await makePlugin(books: [a, b, c], storage: storage)

        plugin.moveUp(bookID: a.id)    // ya es el primero: no cambia
        #expect(plugin.data.orderedBookIDs == [a.id, b.id, c.id])

        plugin.moveDown(bookID: c.id)  // ya es el último: no cambia
        #expect(plugin.data.orderedBookIDs == [a.id, b.id, c.id])

        plugin.moveUp(bookID: c.id)    // [A, C, B]
        #expect(plugin.data.orderedBookIDs == [a.id, c.id, b.id])

        plugin.moveDown(bookID: a.id)  // [C, A, B]
        await plugin.lastSave?.value

        #expect(plugin.data.orderedBookIDs == [c.id, a.id, b.id])
        #expect(storage.savedQueues.last == plugin.data)
    }

    @Test("Al borrar un libro, el núcleo avisa y el plugin lo saca de la cola")
    func deletingBookRemovesFromQueue() async {
        let kept = Book(title: "Se queda")
        let removed = Book(title: "Se borra")
        let storage = SpyReadingQueueStorageProvider(dataToLoad: ReadingQueueData(orderedBookIDs: [kept.id, removed.id]))
        let (plugin, library) = await makePlugin(books: [kept, removed], storage: storage)

        library.removeBook(id: removed.id)
        await plugin.lastSave?.value

        #expect(plugin.data.orderedBookIDs == [kept.id])
        #expect(storage.savedQueues.last == plugin.data)
    }

    @Test("Al empezar o terminar un libro, sale de la cola de próximos libros")
    func changingStatusOutOfPendingRemovesFromQueue() async {
        let started = Book(title: "Empiezo", status: .pendiente)
        let finished = Book(title: "Termino", status: .pendiente)
        let kept = Book(title: "Sigue pendiente", status: .pendiente)
        let storage = SpyReadingQueueStorageProvider(
            dataToLoad: ReadingQueueData(orderedBookIDs: [started.id, finished.id, kept.id])
        )
        let (plugin, library) = await makePlugin(books: [started, finished, kept], storage: storage)

        library.advanceStatus(id: started.id) // Pendiente → Leyendo

        var edited = finished
        edited.status = .terminado
        library.updateBook(edited)
        await plugin.lastSave?.value

        #expect(plugin.data.orderedBookIDs == [kept.id])
        #expect(storage.savedQueues.last == plugin.data)
    }
}
#endif
