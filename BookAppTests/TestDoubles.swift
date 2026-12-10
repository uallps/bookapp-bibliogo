import Foundation
@testable import BookApp

// Dobles de prueba: objetos que ocupan el lugar de una dependencia de verdad
// (el disco, un plugin...) para que la prueba controle lo que pasa y lo revise.

/// Un fallo inventado, para probar qué hace el código cuando algo va mal.
struct SimulatedError: Error {}

/// Espía de almacenamiento del núcleo: devuelve los datos que le digamos, apunta cada
/// guardado y, si se le pide, falla al cargar.
final class SpyStorageProvider: StorageProvider {
    var booksToLoad: [Book]
    var progressToLoad: [ReadingProgress] = []
    var notesToLoad: [BookNote] = []
    var reviewsToLoad: [BookReview] = []
    var failsOnLoad = false

    /// Cada lista que le han mandado guardar, en orden.
    private(set) var savedBooks: [[Book]] = []
    private(set) var savedProgress: [[ReadingProgress]] = []
    private(set) var savedNotes: [[BookNote]] = []
    private(set) var savedReviews: [[BookReview]] = []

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

    func loadProgress() async throws -> [ReadingProgress] {
        if failsOnLoad { throw SimulatedError() }
        return progressToLoad
    }

    func saveProgress(progress: [ReadingProgress]) async throws {
        savedProgress.append(progress)
    }

    func loadNotes() async throws -> [BookNote] {
        if failsOnLoad { throw SimulatedError() }
        return notesToLoad
    }

    func saveNotes(notes: [BookNote]) async throws {
        savedNotes.append(notes)
    }

    func loadReviews() async throws -> [BookReview] {
        if failsOnLoad { throw SimulatedError() }
        return reviewsToLoad
    }

    func saveReviews(reviews: [BookReview]) async throws {
        savedReviews.append(reviews)
    }
}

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
