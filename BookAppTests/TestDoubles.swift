import Foundation
@testable import BookApp

// Dobles de prueba: objetos que ocupan el lugar de una dependencia de verdad
// (el disco, un plugin...) para que la prueba controle lo que pasa y lo revise.

/// Un fallo inventado, para probar qué hace el código cuando algo va mal.
struct SimulatedError: Error {}

/// Espía de almacenamiento del Core: devuelve los libros que le digamos, apunta cada
/// guardado y, si se le pide, falla al cargar.
final class SpyStorageProvider: StorageProvider {
    var booksToLoad: [Book]
    var failsOnLoad = false

    /// Cada lista que le han mandado guardar, en orden.
    private(set) var savedBooks: [[Book]] = []

    init(booksToLoad: [Book] = []) {
        self.booksToLoad = booksToLoad
    }

    func loadBooks() async throws -> [Book] {
        if failsOnLoad { throw SimulatedError() }
        return booksToLoad
    }

    func saveBooks(books: [Book]) async throws {
        savedBooks.append(books)
    }
}

#if Categorias
/// Lo mismo para las categorías (F3).
final class SpyCategoryStorageProvider: CategoryStorageProvider {
    var dataToLoad: CategoryData?
    private(set) var savedData: [CategoryData] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(dataToLoad: CategoryData? = nil) {
        self.dataToLoad = dataToLoad
    }

    func loadCategories() async throws -> CategoryData {
        guard let dataToLoad else { throw SimulatedError() }
        return dataToLoad
    }

    func saveCategories(_ data: CategoryData) async throws {
        savedData.append(data)
    }
}
#endif

/// Espía de plugin de datos: apunta los avisos del registro, en orden.
final class SpyDataPlugin: DataPlugin {
    let name = "Espía"
    private(set) var events: [String] = []

    init() {}
    /// Lo pide el protocolo: así lo crearía el registro desde un manifiesto.
    init(context: PluginContext) {}

    func willDeleteBook(_ book: Book) {
        events.append("antes de borrar «" + book.title + "»")
    }

    func didDeleteBook(id: UUID) {
        events.append("después de borrar")
    }

    func didChangeStatus(of book: Book, from oldStatus: ReadingStatus) {
        events.append("«" + book.title + "»: " + oldStatus.rawValue + " → " + book.status.rawValue)
    }
}

/// Crea el ViewModel con un espía y un registro propio, y espera a que cargue.
/// Así la carga no llega a mitad de la prueba.
func makeViewModel(storage: SpyStorageProvider = SpyStorageProvider(),
                   registry: PluginRegistry = PluginRegistry()) async -> BookListViewModel {
    let viewModel = BookListViewModel(storageProvider: storage, registry: registry)
    await viewModel.loadBooks()
    return viewModel
}

/// Un calendario fijo (gregoriano, en UTC), para que las fechas no dependan de la zona
/// horaria del equipo que ejecuta las pruebas.
let testCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}()

/// Un día concreto a mediodía, en el calendario de las pruebas.
func makeDate(year: Int, month: Int, day: Int) -> Date {
    testCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
}

/// Una carpeta temporal nueva y vacía. Cada prueba usa la suya.
func makeTemporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("BookAppTests-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
}

/// Unos ajustes propios para una suite, vacíos al empezar: así las pruebas no leen
/// ni cambian los ajustes de la app de verdad.
func makeDefaults(_ suiteName: String) -> UserDefaults {
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

// MARK: - Dobles de los contratos entre características
//
// Las pruebas de una característica que usa datos de otra (páginas, valoraciones,
// categorías, el siguiente libro) registran uno de estos dobles en lugar de la otra
// característica: así sus pruebas compilan y pasan en cualquier producto, lleve o no
// la característica de verdad, igual que la app.

/// Doble de quien guarda las páginas de los libros (`PageProvider`).
final class FakePageProvider: FeaturePlugin, PageProvider {
    let name = "Páginas (doble de prueba)"
    var pagesByBook: [UUID: (current: Int, total: Int)] = [:]

    /// - Parameter totals: el total de páginas de cada libro (página actual 0).
    init(totals: [UUID: Int] = [:]) {
        pagesByBook = totals.mapValues { (current: 0, total: $0) }
    }

    init(context: PluginContext) {}

    func pages(for bookID: UUID) -> (current: Int, total: Int)? {
        pagesByBook[bookID]
    }

    func setPages(current: Int, total: Int, for bookID: UUID) {
        pagesByBook[bookID] = (current, total)
    }
}

/// Doble de quien guarda las valoraciones (`RatingProvider`).
final class FakeRatingProvider: FeaturePlugin, RatingProvider {
    let name = "Valoraciones (doble de prueba)"
    var averages: [UUID: Double] = [:]
    /// Las valoraciones que le han pedido añadir, en orden.
    private(set) var added: [(bookID: UUID, stars: Int, comment: String)] = []

    init(averages: [UUID: Double] = [:]) {
        self.averages = averages
    }

    init(context: PluginContext) {}

    func averageRating(for bookID: UUID) -> Double? {
        averages[bookID]
    }

    func addRating(_ stars: Int, comment: String, for bookID: UUID) {
        added.append((bookID, stars, comment))
        averages[bookID] = Double(stars)
    }
}

/// Doble de quien guarda las categorías (`CategoryProvider`).
final class FakeCategoryProvider: FeaturePlugin, CategoryProvider {
    let name = "Categorías (doble de prueba)"
    var namesByBook: [UUID: [String]] = [:]

    init(namesByBook: [UUID: [String]] = [:]) {
        self.namesByBook = namesByBook
    }

    init(context: PluginContext) {}

    func categoryNames(for bookID: UUID) -> [String] {
        namesByBook[bookID] ?? []
    }

    func assignCategory(named name: String, to bookID: UUID) {
        if !categoryNames(for: bookID).contains(name) {
            namesByBook[bookID, default: []].append(name)
        }
    }
}

/// Doble de quien decide el siguiente libro (`NextBookProvider`), por ejemplo una cola.
final class FakeNextBookProvider: FeaturePlugin, NextBookProvider {
    let name = "Siguiente libro (doble de prueba)"
    var nextBookID: UUID?

    init(nextBookID: UUID? = nil) {
        self.nextBookID = nextBookID
    }

    init(context: PluginContext) {}

    func suggestedNextBook(in books: [Book]) -> Book? {
        books.first { $0.id == nextBookID }
    }
}
