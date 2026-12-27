#if Sagas
import Foundation
import SwiftUI
import Testing
@testable import BookApp

/// Espía del almacenamiento de las sagas (O6).
final class SpySagaStorageProvider: SagaStorageProvider {
    var dataToLoad: SagaData?
    private(set) var savedData: [SagaData] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(dataToLoad: SagaData? = nil) {
        self.dataToLoad = dataToLoad
    }

    func loadSagas() async throws -> SagaData {
        guard let dataToLoad else { throw SimulatedError() }
        return dataToLoad
    }

    func saveSagas(_ data: SagaData) async throws {
        savedData.append(data)
    }
}

/// O6 Sagas: las sagas y el orden de sus libros. Lógica pura, sin biblioteca.
@Suite("Sagas: SagaData")
struct SagaDataTests {
    let first = UUID()
    let second = UUID()
    let third = UUID()

    /// Los ids de los libros de una saga, en orden.
    func bookIDs(in sagaID: UUID, _ data: SagaData) -> [UUID] {
        data.entries(in: sagaID).map(\.bookID)
    }

    @Test("Crear una saga: sin repetir nombres (sin distinguir mayúsculas) ni nombres vacíos")
    func addSaga() throws {
        var data = SagaData()

        let duneID = data.addSaga(named: "  Dune ")
        let dune = try #require(duneID)
        let again = data.addSaga(named: "DUNE")
        let empty = data.addSaga(named: "   ")

        #expect(again == dune)
        #expect(empty == nil)
        #expect(data.sagas.map(\.name) == ["Dune"])
    }

    @Test("Los libros entran al final de la saga, numerados 1, 2, 3")
    func setSagaAppends() throws {
        var data = SagaData()
        let sagaID = data.addSaga(named: "Dune")
        let saga = try #require(sagaID)

        data.setSaga(saga, for: first)
        data.setSaga(saga, for: second)
        data.setSaga(saga, for: third)
        data.setSaga(saga, for: second)         // ya estaba: no cambia nada

        #expect(bookIDs(in: saga, data) == [first, second, third])
        #expect(data.entries(in: saga).map(\.order) == [1, 2, 3])
        #expect(data.saga(for: second)?.name == "Dune")
    }

    @Test("Un libro está como mucho en una saga: al cambiarlo, la otra se renumera")
    func setSagaMovesBetweenSagas() throws {
        var data = SagaData()
        let duneID = data.addSaga(named: "Dune")
        let dune = try #require(duneID)
        let fundacionID = data.addSaga(named: "Fundación")
        let fundacion = try #require(fundacionID)
        data.setSaga(dune, for: first)
        data.setSaga(dune, for: second)
        data.setSaga(dune, for: third)

        data.setSaga(fundacion, for: first)

        #expect(data.entries.filter { $0.bookID == first }.count == 1)
        #expect(data.saga(for: first)?.id == fundacion)
        #expect(data.entry(for: first)?.order == 1)
        #expect(bookIDs(in: dune, data) == [second, third])
        #expect(data.entries(in: dune).map(\.order) == [1, 2])
    }

    @Test("Sacar un libro (nil) o meterlo en una saga que no existe lo deja sin saga")
    func setSagaToNothing() throws {
        var data = SagaData()
        let duneID = data.addSaga(named: "Dune")
        let dune = try #require(duneID)
        data.setSaga(dune, for: first)
        data.setSaga(dune, for: second)

        data.setSaga(nil, for: first)
        data.setSaga(UUID(), for: second)

        #expect(data.saga(for: first) == nil)
        #expect(data.saga(for: second) == nil)
        #expect(data.entries.isEmpty)
    }

    @Test("Mover un libro un puesto antes o después; en los extremos no se mueve")
    func move() throws {
        var data = SagaData()
        let sagaID = data.addSaga(named: "Dune")
        let saga = try #require(sagaID)
        for id in [first, second, third] { data.setSaga(saga, for: id) }

        data.move(third, by: -1)
        #expect(bookIDs(in: saga, data) == [first, third, second])

        data.move(first, by: -1)                // ya es el primero
        data.move(second, by: 1)                // ya es el último
        data.move(UUID(), by: 1)                // no está en ninguna saga
        #expect(bookIDs(in: saga, data) == [first, third, second])
        #expect(data.entries(in: saga).map(\.order) == [1, 2, 3])
    }

    @Test("Sacar un libro borrado deja los números seguidos")
    func removeBookRenumbers() throws {
        var data = SagaData()
        let sagaID = data.addSaga(named: "Dune")
        let saga = try #require(sagaID)
        for id in [first, second, third] { data.setSaga(saga, for: id) }

        data.removeBook(second)

        #expect(bookIDs(in: saga, data) == [first, third])
        #expect(data.entries(in: saga).map(\.order) == [1, 2])
    }

    @Test("Borrar una saga deja sus libros sin saga y no toca las demás")
    func removeSaga() throws {
        var data = SagaData()
        let duneID = data.addSaga(named: "Dune")
        let dune = try #require(duneID)
        let fundacionID = data.addSaga(named: "Fundación")
        let fundacion = try #require(fundacionID)
        data.setSaga(dune, for: first)
        data.setSaga(fundacion, for: second)

        data.removeSaga(id: dune)

        #expect(data.sagas.map(\.name) == ["Fundación"])
        #expect(data.saga(for: first) == nil)
        #expect(data.saga(for: second)?.id == fundacion)
    }
}

/// O6 Sagas: el progreso de una saga. Lógica pura: una saga y sus libros.
@Suite("Sagas: SagaProgress")
struct SagaProgressTests {
    let saga = Saga(name: "Dune")

    @Test("El siguiente por leer es el primero no terminado")
    func nextBook() {
        let books = [Book(title: "Dune", status: .terminado),
                     Book(title: "El mesías de Dune", status: .leyendo),
                     Book(title: "Hijos de Dune")]

        let progress = SagaProgress(saga: saga, books: books)

        #expect(progress.nextBook?.title == "El mesías de Dune")
        #expect(progress.finishedCount == 1)
        #expect(progress.progressText == "1 de 3 leídos")
        #expect(progress.booksText == "3 libros")
        #expect(!progress.isCompleted)
    }

    @Test("Terminada si tiene libros y todos están terminados; vacía, no")
    func completed() {
        let done = SagaProgress(saga: saga, books: [Book(title: "Dune", status: .terminado)])
        let empty = SagaProgress(saga: saga, books: [])

        #expect(done.isCompleted)
        #expect(done.nextBook == nil)
        #expect(done.booksText == "1 libro")
        #expect(!empty.isCompleted)
        #expect(empty.progressText == "0 de 0 leídos")
    }
}

/// O6 Sagas: el plugin, con una biblioteca con un espía y su propio registro.
@Suite("Plugin: SagaPlugin (O6)", .serialized)
final class SagaPluginTests {
    static let suiteName = "BookAppTests.SagaPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    let dune = Book(title: "Dune", status: .terminado)
    let mesias = Book(title: "El mesías de Dune", status: .leyendo)
    let hijos = Book(title: "Hijos de Dune")
    let klara = Book(title: "Klara y el Sol")

    /// La biblioteca (con un espía) y el plugin registrado en su registro, como en la app.
    func makePlugin(books: [Book]? = nil,
                    storage: SpySagaStorageProvider = SpySagaStorageProvider())
        async -> (SagaPlugin, BookListViewModel, PluginRegistry) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books ?? [dune, mesias, hijos, klara]),
                                          registry: registry)
        let plugin = SagaPlugin(library: library, storageProvider: storage, defaults: defaults)
        await plugin.loadSagas()
        registry.register(plugin)
        return (plugin, library, registry)
    }

    /// El plugin con la saga «Dune» y sus tres libros en orden.
    func makePluginWithSaga(storage: SpySagaStorageProvider = SpySagaStorageProvider())
        async throws -> (SagaPlugin, BookListViewModel, PluginRegistry, UUID) {
        let (plugin, library, registry) = await makePlugin(storage: storage)
        let saga = try #require(plugin.addSaga(named: "Dune"))
        for book in [dune, mesias, hijos] { plugin.setSaga(saga, for: book.id) }
        return (plugin, library, registry, saga)
    }

    @Test("Sin fichero, no hay ninguna saga")
    func startsWithoutSagas() async {
        let (plugin, _, _) = await makePlugin()

        #expect(plugin.sagas.isEmpty)
        #expect(plugin.saga(for: dune.id) == nil)
    }

    @Test("Carga las sagas guardadas, con sus libros y su orden")
    func loadsSavedSagas() async {
        let saga = Saga(name: "Dune")
        let saved = SagaData(sagas: [saga], entries: [SagaEntry(bookID: mesias.id, sagaID: saga.id, order: 2),
                                                      SagaEntry(bookID: dune.id, sagaID: saga.id, order: 1)])

        let (plugin, _, _) = await makePlugin(storage: SpySagaStorageProvider(dataToLoad: saved))

        #expect(plugin.saga(for: dune.id) == saga)
        #expect(plugin.order(of: mesias.id) == 2)
        #expect(plugin.books(in: saga.id).map(\.title) == ["Dune", "El mesías de Dune"])
    }

    @Test("Crear una saga desde el detalle mete en ella el libro")
    func createSagaForBook() async throws {
        let (plugin, _, _) = await makePlugin()

        plugin.createSaga(named: "Fundación", for: klara.id)
        plugin.createSaga(named: "   ", for: dune.id)         // sin nombre: no hace nada

        #expect(plugin.sagas.map(\.name) == ["Fundación"])
        #expect(plugin.saga(for: klara.id)?.name == "Fundación")
        #expect(plugin.order(of: klara.id) == 1)
        #expect(plugin.saga(for: dune.id) == nil)
    }

    @Test("Los libros de la saga y el siguiente por leer salen de la biblioteca")
    func progressFromLibrary() async throws {
        let (plugin, _, _, saga) = try await makePluginWithSaga()

        #expect(plugin.books(in: saga).map(\.title) == ["Dune", "El mesías de Dune", "Hijos de Dune"])
        #expect(plugin.nextBook(in: saga)?.title == "El mesías de Dune")
        #expect(plugin.allProgress.map(\.progressText) == ["1 de 3 leídos"])
        #expect(plugin.nextBook(in: UUID()) == nil)
        #expect(plugin.books(in: UUID()).isEmpty)
    }

    @Test("Mover un libro cambia el orden de la saga")
    func moveBook() async throws {
        let (plugin, _, _, saga) = try await makePluginWithSaga()

        plugin.move(hijos.id, by: -1)

        #expect(plugin.books(in: saga).map(\.title) == ["Dune", "Hijos de Dune", "El mesías de Dune"])
        #expect(plugin.order(of: hijos.id) == 2)
    }

    @Test("El selector del detalle: elegir una saga la pone y «ninguna» la quita")
    func selectionBinding() async throws {
        let (plugin, _, _, saga) = try await makePluginWithSaga()
        let binding = plugin.selectionBinding(for: klara.id)
        #expect(binding.wrappedValue == SagaPlugin.noSaga)

        binding.wrappedValue = saga.uuidString
        #expect(plugin.saga(for: klara.id)?.id == saga)
        #expect(plugin.order(of: klara.id) == 4)

        binding.wrappedValue = SagaPlugin.noSaga
        #expect(plugin.saga(for: klara.id) == nil)
    }

    @Test("Borrar una saga deja sus libros sin saga")
    func removeSaga() async throws {
        let (plugin, _, _, saga) = try await makePluginWithSaga()

        plugin.removeSaga(id: saga)

        #expect(plugin.sagas.isEmpty)
        #expect(plugin.saga(for: dune.id) == nil)
    }

    @Test("Cada cambio se guarda, en orden")
    func changesAreSaved() async throws {
        let storage = SpySagaStorageProvider()
        let (plugin, _, _, saga) = try await makePluginWithSaga(storage: storage)

        plugin.move(dune.id, by: 1)
        await plugin.lastSave?.value

        let last = try #require(storage.savedData.last)
        #expect(last.sagas == plugin.data.sagas)
        #expect(last.entries(in: saga).map(\.bookID) == [mesias.id, dune.id, hijos.id])
    }

    // MARK: - Avisos del núcleo

    @Test("Al borrar un libro, el núcleo avisa y el plugin lo saca de su saga y renumera")
    func deletingABookRenumbers() async throws {
        let (plugin, library, _, saga) = try await makePluginWithSaga()

        library.removeBook(id: dune.id)

        #expect(plugin.data.entry(for: dune.id) == nil)
        #expect(plugin.books(in: saga).map(\.title) == ["El mesías de Dune", "Hijos de Dune"])
        #expect(plugin.order(of: mesias.id) == 1)
        #expect(plugin.order(of: hijos.id) == 2)
    }

    @Test("Borrar un libro que no está en ninguna saga no cambia ni guarda nada")
    func deletingABookOutsideSagas() async throws {
        let storage = SpySagaStorageProvider()
        let (plugin, library, _, _) = try await makePluginWithSaga(storage: storage)
        await plugin.lastSave?.value
        let saves = storage.savedData.count
        let entries = plugin.data.entries

        library.removeBook(id: klara.id)
        await plugin.lastSave?.value

        #expect(storage.savedData.count == saves)
        #expect(plugin.data.entries == entries)
    }

    @Test("Al cambiar de estado un libro, cambian el siguiente por leer y las sagas terminadas")
    func statusChangesUpdateProgress() async throws {
        let (plugin, library, _, saga) = try await makePluginWithSaga()
        #expect(plugin.completedSagas(books: library.books).isEmpty)

        library.advanceStatus(id: mesias.id)    // Leyendo → Terminado
        #expect(plugin.nextBook(in: saga)?.title == "Hijos de Dune")

        var finished = hijos
        finished.status = .terminado
        library.updateBook(finished)            // en el detalle
        #expect(plugin.nextBook(in: saga) == nil)
        #expect(plugin.completedSagas(books: library.books).map(\.id) == [saga])
    }

    // MARK: - Ajustes

    @Test("El ajuste «Mostrar sagas» se guarda y quita la pantalla de la barra lateral")
    func settingHidesScreen() async {
        let (plugin, _, registry) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(registry.screens().map(\.title) == ["Sagas"])

        plugin.showSagas = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showSagas") as? Bool == false)
        #expect(registry.screens().isEmpty)
    }

    @Test("El ajuste guardado se lee al crear el plugin")
    func settingIsRestored() async {
        defaults.set(false, forKey: "showSagas")

        let (plugin, _, _) = await makePlugin()

        #expect(!plugin.showSagas)
    }
}
#endif
