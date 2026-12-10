#if Sugerencia
import Foundation
import Testing
@testable import BookApp

/// O1 Sugerencia: las estrategias de selección. Lógica pura: libros, páginas y criterios.
@Suite("Sugerencia: SuggestionStrategy")
struct SuggestionStrategyTests {
    let shortBook = Book(title: "El principito", author: "Antoine de Saint-Exupéry", status: .pendiente)
    let mediumBook = Book(title: "Klara y el Sol", author: "Kazuo Ishiguro", status: .pendiente)
    let longBook = Book(title: "Dune", author: "Frank Herbert", status: .pendiente)
    let readingBook = Book(title: "1984", author: "George Orwell", status: .leyendo)
    let finishedBook = Book(title: "Fundación", author: "Isaac Asimov", status: .terminado)

    var allBooks: [Book] { [shortBook, mediumBook, longBook, readingBook, finishedBook] }

    /// El total de páginas de cada libro (lo que daría quien guarda las páginas).
    var allPages: [UUID: Int] {
        [shortBook.id: 120, mediumBook.id: 300, longBook.id: 600, readingBook.id: 250]
    }

    /// Las páginas de un diccionario, como las pide la estrategia.
    func pages(_ totals: [UUID: Int]) -> (UUID) -> Int? {
        { totals[$0] }
    }

    // MARK: - Estrategia aleatoria (O1a)

    @Test("Aleatoria: sin libros pendientes devuelve nil")
    func randomWithoutPendingReturnsNil() {
        let strategy = RandomSuggestionStrategy()

        #expect(strategy.suggest(from: [], totalPages: { _ in nil }, criteria: SuggestionCriteria(), excluding: nil) == nil)
        #expect(strategy.suggest(from: [readingBook, finishedBook], totalPages: { _ in nil }, criteria: SuggestionCriteria(), excluding: nil) == nil)
    }

    @Test("Aleatoria: elige solo libros pendientes y calcula páginas y tiempo estimado")
    func randomPicksPendingWithEstimate() throws {
        let strategy = RandomSuggestionStrategy()

        let suggestion = try #require(
            strategy.suggest(from: [shortBook, readingBook, finishedBook], totalPages: pages(allPages),
                             criteria: SuggestionCriteria(), excluding: nil)
        )

        #expect(suggestion.book.id == shortBook.id)
        #expect(suggestion.totalPages == 120)
        #expect(suggestion.estimatedReadingTime == RandomSuggestionStrategy.formatReadingTime(pages: 120))
        #expect(suggestion.reason == "Elegido al azar entre tu único libro pendiente.")
    }

    @Test("Aleatoria: evita repetir el libro excluido si hay más pendientes")
    func randomExcludesCurrentWhenPossible() throws {
        let strategy = RandomSuggestionStrategy()
        let twoPending = [shortBook, mediumBook]

        let suggestion = try #require(
            strategy.suggest(from: twoPending, totalPages: { _ in nil }, criteria: SuggestionCriteria(), excluding: shortBook.id)
        )

        #expect(suggestion.book.id == mediumBook.id)
        #expect(suggestion.totalPages == nil)
        #expect(suggestion.estimatedReadingTime == nil)
        #expect(suggestion.reason == "Elegido al azar entre tus 2 libros pendientes.")
    }

    @Test("Aleatoria: si solo hay un pendiente, lo propone aunque esté excluido")
    func randomKeepsOnlyPendingEvenIfExcluded() throws {
        let strategy = RandomSuggestionStrategy()

        let suggestion = try #require(
            strategy.suggest(from: [shortBook], totalPages: { _ in nil }, criteria: SuggestionCriteria(), excluding: shortBook.id)
        )

        #expect(suggestion.book.id == shortBook.id)
    }

    @Test("Formato del tiempo estimado de lectura (mínimo 15 min, horas a partir de 60 min)",
          arguments: [(5, "~15 min"), (20, "~34 min"), (70, "~2.0 h")])
    func formatReadingTime(pages: Int, expected: String) {
        #expect(RandomSuggestionStrategy.formatReadingTime(pages: pages) == expected)
    }

    // MARK: - Estrategia por tiempo y extensión (O1b)

    @Test("Tiempo y extensión: sin libros pendientes devuelve nil")
    func timeAndLengthWithoutPendingReturnsNil() {
        let strategy = TimeAndLengthSuggestionStrategy()

        #expect(strategy.suggest(from: [readingBook, finishedBook], totalPages: pages(allPages),
                                 criteria: SuggestionCriteria(), excluding: nil) == nil)
    }

    @Test("Tiempo y extensión: sin páginas registradas propone un pendiente de respaldo")
    func timeAndLengthFallsBackWithoutPages() throws {
        let strategy = TimeAndLengthSuggestionStrategy()

        let suggestion = try #require(
            strategy.suggest(from: [shortBook, mediumBook], totalPages: { _ in nil }, criteria: SuggestionCriteria(), excluding: shortBook.id)
        )

        #expect(suggestion.book.id == mediumBook.id)
        #expect(suggestion.totalPages == nil)
        #expect(suggestion.estimatedReadingTime == nil)
        #expect(suggestion.reason.contains("no hay páginas"))
    }

    @Test("Tiempo y extensión: elige el libro que encaja con los criterios y más se acerca al objetivo")
    func timeAndLengthPicksExactMatchClosestToTarget() throws {
        let strategy = TimeAndLengthSuggestionStrategy()

        // Tiempo corto (≤ 150 págs., objetivo 120): encaja el corto (120 págs.)
        let shortResult = try #require(
            strategy.suggest(from: allBooks, totalPages: pages(allPages),
                             criteria: SuggestionCriteria(availableTime: .short, preferredLength: .any), excluding: nil)
        )
        #expect(shortResult.book.id == shortBook.id)
        #expect(shortResult.totalPages == 120)
        #expect(shortResult.reason.contains("Encaja con"))

        // Sin prisa y largo (> 400 págs., objetivo 500): encaja Dune (600 págs.)
        let longResult = try #require(
            strategy.suggest(from: allBooks, totalPages: pages(allPages),
                             criteria: SuggestionCriteria(availableTime: .long, preferredLength: .long), excluding: nil)
        )
        #expect(longResult.book.id == longBook.id)
        #expect(longResult.totalPages == 600)
        #expect(longResult.reason.contains("Encaja con"))
    }

    @Test("Tiempo y extensión: si ninguno encaja exacto, propone el más cercano a los criterios")
    func timeAndLengthFallsBackToClosestWhenNoExactMatch() throws {
        let strategy = TimeAndLengthSuggestionStrategy()
        // Solo hay un libro de 300 págs. y otro de 600 págs.; pedimos tiempo corto (objetivo 120, máx 150)
        let books = [mediumBook, longBook]
        let criteria = SuggestionCriteria(availableTime: .short, preferredLength: .short)

        let suggestion = try #require(
            strategy.suggest(from: books, totalPages: pages(allPages), criteria: criteria, excluding: nil)
        )

        #expect(suggestion.book.id == mediumBook.id)
        #expect(suggestion.reason.contains("opción más cercana"))
    }

    @Test("Tiempo y extensión: evita repetir el libro actual cuando hay otro candidato")
    func timeAndLengthExcludesCurrentCandidate() throws {
        let strategy = TimeAndLengthSuggestionStrategy()
        let criteria = SuggestionCriteria(availableTime: .medium, preferredLength: .any)

        let first = try #require(
            strategy.suggest(from: [shortBook, mediumBook], totalPages: pages(allPages), criteria: criteria, excluding: nil)
        )
        let second = try #require(
            strategy.suggest(from: [shortBook, mediumBook], totalPages: pages(allPages), criteria: criteria, excluding: first.book.id)
        )

        #expect(first.book.id == mediumBook.id)      // 300 más cerca de 260 que 120
        #expect(second.book.id == shortBook.id)
    }

    @Test("PreferredLength clasifica los límites de páginas correctamente")
    func preferredLengthBoundaries() {
        #expect(PreferredLength.any.matches(pages: 1))
        #expect(PreferredLength.short.matches(pages: 200))
        #expect(!PreferredLength.short.matches(pages: 201))
        #expect(PreferredLength.medium.matches(pages: 201))
        #expect(PreferredLength.medium.matches(pages: 400))
        #expect(!PreferredLength.medium.matches(pages: 401))
        #expect(PreferredLength.long.matches(pages: 401))
    }
}

/// O1 Sugerencia: el plugin. Mantiene la sugerencia actual, reacciona a los avisos del núcleo
/// y guarda su ajuste de visibilidad.
@Suite("Plugin: SuggestionPlugin (O1)", .serialized)
final class SuggestionPluginTests {
    static let suiteName = "BookAppTests.SuggestionPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    /// La biblioteca (con un espía) y el plugin registrado en un registro propio.
    func makePlugin(
        books: [Book] = [],
        pages: [UUID: Int] = [:],
        strategy: SuggestionStrategy = TimeAndLengthSuggestionStrategy()
    ) async -> (SuggestionPlugin, BookListViewModel, PluginRegistry) {
        let registry = PluginRegistry()
        // Las páginas las da un doble de quien las guarda: la sugerencia no sabe de quién son.
        registry.register(FakePageProvider(totals: pages))
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = SuggestionPlugin(library: library, strategy: strategy, defaults: defaults, registry: registry)
        registry.register(plugin)
        return (plugin, library, registry)
    }

    @Test("ensureSuggestion calcula una sugerencia la primera vez y la mantiene si sigue pendiente")
    func ensureSuggestionCalculatesAndKeepsCurrent() async throws {
        let bookA = Book(title: "Klara y el Sol", status: .pendiente)
        let bookB = Book(title: "Dune", status: .pendiente)
        let (plugin, _, _) = await makePlugin(books: [bookA, bookB], strategy: RandomSuggestionStrategy())

        #expect(plugin.currentSuggestion == nil)

        plugin.ensureSuggestion()
        let first = try #require(plugin.displayedSuggestion)

        plugin.ensureSuggestion()
        #expect(plugin.displayedSuggestion == first)
    }

    @Test("suggestNext evita repetir la sugerencia actual si hay otro pendiente")
    func suggestNextAvoidsCurrent() async throws {
        let bookA = Book(title: "Klara y el Sol", status: .pendiente)
        let bookB = Book(title: "Dune", status: .pendiente)
        let (plugin, _, _) = await makePlugin(books: [bookA, bookB], strategy: RandomSuggestionStrategy())

        plugin.suggestNext(avoidCurrent: false)
        let first = try #require(plugin.currentSuggestion)

        plugin.suggestNext(avoidCurrent: true)
        let second = try #require(plugin.currentSuggestion)

        #expect(second.book.id != first.book.id)
    }

    @Test("startReading pasa el libro a Leyendo y propone el siguiente pendiente")
    func startReadingAdvancesStatusAndSuggestsNext() async throws {
        let bookA = Book(title: "Klara y el Sol", status: .pendiente)
        let bookB = Book(title: "Dune", status: .pendiente)
        let pages = [bookA.id: 250, bookB.id: 600]
        let (plugin, library, _) = await makePlugin(books: [bookA, bookB], pages: pages)
        plugin.ensureSuggestion()
        let first = try #require(plugin.currentSuggestion)
        #expect(first.book.id == bookA.id)

        plugin.startReading(first.book)

        #expect(library.books.first { $0.id == bookA.id }?.status == .leyendo)
        #expect(plugin.currentSuggestion?.book.id == bookB.id)
    }

    @Test("Al cambiar el estado del libro sugerido en el núcleo, se limpia la sugerencia")
    func statusChangeClearsSuggestion() async throws {
        let suggested = Book(title: "Klara y el Sol", status: .pendiente)
        let other = Book(title: "Dune", status: .pendiente)
        let pages = [suggested.id: 260, other.id: 600]
        let (plugin, library, _) = await makePlugin(books: [suggested, other], pages: pages)
        plugin.ensureSuggestion()
        #expect(plugin.currentSuggestion?.book.id == suggested.id)

        // Cambiar otro libro no limpia la sugerencia actual
        library.advanceStatus(id: other.id)
        #expect(plugin.currentSuggestion?.book.id == suggested.id)

        // Cambiar el libro sugerido (Pendiente → Leyendo) sí la limpia
        library.advanceStatus(id: suggested.id)
        #expect(plugin.currentSuggestion == nil)
        #expect(plugin.displayedSuggestion == nil)
    }

    @Test("Al borrar el libro sugerido en el núcleo, se limpia la sugerencia")
    func deletingSuggestedBookClearsSuggestion() async {
        let suggested = Book(title: "Klara y el Sol", status: .pendiente)
        let other = Book(title: "Dune", status: .pendiente)
        let pages = [suggested.id: 260, other.id: 600]
        let (plugin, library, _) = await makePlugin(books: [suggested, other], pages: pages)
        plugin.ensureSuggestion()
        #expect(plugin.currentSuggestion?.book.id == suggested.id)

        // Borrar otro libro mantiene la sugerencia
        library.removeBook(id: other.id)
        #expect(plugin.currentSuggestion?.book.id == suggested.id)

        // Borrar el libro sugerido la limpia
        library.removeBook(id: suggested.id)
        #expect(plugin.currentSuggestion == nil)
        #expect(plugin.displayedSuggestion == nil)
    }

    @Test("Si el producto tiene una cola de lectura (NextBookProvider), propone su primer libro")
    func prefersNextBookProviderWhenAvailable() async {
        let firstInQueue = Book(title: "Dune", status: .pendiente)
        let closerMatch = Book(title: "Klara y el Sol", status: .pendiente)
        let pages = [firstInQueue.id: 600, closerMatch.id: 260]
        let (plugin, _, registry) = await makePlugin(books: [firstInQueue, closerMatch], pages: pages)
        // Un doble de la cola: la sugerencia solo ve «el siguiente libro», no la cola.
        registry.register(FakeNextBookProvider(nextBookID: firstInQueue.id))

        plugin.ensureSuggestion()

        #expect(plugin.currentSuggestion?.book.id == firstInQueue.id)
        #expect(plugin.currentSuggestion?.totalPages == 600)
        #expect(plugin.currentSuggestion?.reason == "Es el primer libro de tu cola de lectura.")
    }

#if ColaLectura
    @Test("Con O8 Cola de lectura en el producto, la cola de verdad cumple NextBookProvider")
    func realReadingQueueIsANextBookProvider() async {
        let firstInQueue = Book(title: "Dune", status: .pendiente)
        let closerMatch = Book(title: "Klara y el Sol", status: .pendiente)
        let pages = [firstInQueue.id: 600, closerMatch.id: 260]
        let (plugin, library, registry) = await makePlugin(books: [firstInQueue, closerMatch], pages: pages)
        let queuePlugin = ReadingQueuePlugin(
            library: library,
            storageProvider: InlineSpyReadingQueueStorageProvider(dataToLoad: ReadingQueueData(orderedBookIDs: [firstInQueue.id]))
        )
        await queuePlugin.loadQueue()
        registry.register(queuePlugin)

        plugin.ensureSuggestion()

        #expect(plugin.currentSuggestion?.book.id == firstInQueue.id)
    }
#endif

    @Test("El ajuste «Mostrar sugerencias de lectura» se guarda y quita la pantalla de la barra lateral")
    func settingHidesScreen() async {
        let (plugin, _, registry) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.screenTitle == "Sugerencia")
        #expect(registry.screens().count == 1)

        plugin.showSuggestions = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showReadingSuggestions") as? Bool == false)
        #expect(registry.screens().isEmpty)
    }
}

#if ColaLectura
/// Espía mínimo de la cola de lectura para probar la interacción O1 + O8 sin tocar disco.
private final class InlineSpyReadingQueueStorageProvider: ReadingQueueStorageProvider {
    var dataToLoad: ReadingQueueData
    init(dataToLoad: ReadingQueueData = ReadingQueueData(orderedBookIDs: [])) {
        self.dataToLoad = dataToLoad
    }
    func loadQueue() async throws -> ReadingQueueData { dataToLoad }
    func saveQueue(_ data: ReadingQueueData) async throws {}
}
#endif
#endif
