#if ResumenAnual
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de las fechas de fin (O4).
final class SpyFinishRecordStorageProvider: FinishRecordStorageProvider {
    var recordsToLoad: [FinishRecord]
    private(set) var savedLists: [[FinishRecord]] = []

    init(recordsToLoad: [FinishRecord] = []) {
        self.recordsToLoad = recordsToLoad
    }

    func loadRecords() async throws -> [FinishRecord] {
        recordsToLoad
    }

    func saveRecords(_ records: [FinishRecord]) async throws {
        savedLists.append(records)
    }
}

/// O4 Resumen anual: las cifras de un año. Lógica pura: registros y funciones de entrada.
@Suite("Resumen anual: AnnualSummary")
struct AnnualSummaryTests {
    let dune = Book(title: "Dune", status: .terminado)
    let klara = Book(title: "Klara y el Sol", status: .terminado)
    let junco = Book(title: "El infinito en un junco", status: .terminado)
    let pages: [String: Int] = ["Dune": 600, "Klara y el Sol": 300]
    let ratings: [String: Double] = ["Dune": 4.5, "Klara y el Sol": 5]

    func makeSummary(year: Int, records: [FinishRecord], books: [Book]? = nil) -> AnnualSummary {
        let library = books ?? [dune, klara, junco]
        let byID = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0.title) })
        return AnnualSummary(
            year: year,
            records: records,
            books: library,
            pages: { id in byID[id].flatMap { pages[$0] } },
            rating: { id in byID[id].flatMap { ratings[$0] } },
            calendar: testCalendar
        )
    }

    var records: [FinishRecord] {
        [
            FinishRecord(bookID: klara.id, finishedAt: makeDate(year: 2026, month: 3, day: 10)),
            FinishRecord(bookID: dune.id, finishedAt: makeDate(year: 2026, month: 1, day: 5)),
            FinishRecord(bookID: junco.id, finishedAt: makeDate(year: 2025, month: 12, day: 31)),
        ]
    }

    @Test("Cuenta solo los libros terminados ese año, del más antiguo al más reciente")
    func entriesOfTheYear() {
        let summary = makeSummary(year: 2026, records: records)

        #expect(summary.finishedCount == 2)
        #expect(summary.entries.map(\.book.title) == ["Dune", "Klara y el Sol"])
    }

    @Test("Suma las páginas (F1) de los terminados que las tienen")
    func pagesRead() {
        #expect(makeSummary(year: 2026, records: records).pagesRead == 900)
        // El junco no tiene páginas: 0, no un error.
        #expect(makeSummary(year: 2025, records: records).pagesRead == 0)
    }

    @Test("El mejor valorado del año (F4); sin valoraciones, ninguno")
    func bestRated() {
        let best = makeSummary(year: 2026, records: records).bestRated

        #expect(best?.book.title == "Klara y el Sol")
        #expect(best?.rating == 5)
        #expect(makeSummary(year: 2025, records: records).bestRated == nil)
    }

    @Test("Agrupa por meses y elige el mes con más libros (en empate, el primero)")
    func months() {
        let extra = Book(title: "Otro", status: .terminado)
        let withExtra = records + [FinishRecord(bookID: extra.id, finishedAt: makeDate(year: 2026, month: 3, day: 20))]

        let summary = makeSummary(year: 2026, records: withExtra, books: [dune, klara, junco, extra])

        #expect(summary.months.map(\.number) == [1, 3])
        #expect(summary.months.map(\.name) == ["Enero", "Marzo"])
        #expect(summary.busiestMonth?.number == 3)
        // Empate (un libro en enero y otro en marzo): gana enero.
        #expect(makeSummary(year: 2026, records: records).busiestMonth?.number == 1)
    }

    @Test("Un libro borrado ya no cuenta, aunque quede su fecha")
    func deletedBooksDoNotCount() {
        let summary = makeSummary(year: 2026, records: records, books: [klara])

        #expect(summary.entries.map(\.book.title) == ["Klara y el Sol"])
    }

    @Test("Un año sin libros: todo a cero y sin mes destacado")
    func emptyYear() {
        let summary = makeSummary(year: 2020, records: records)

        #expect(summary.finishedCount == 0)
        #expect(summary.pagesRead == 0)
        #expect(summary.busiestMonth == nil)
    }

    @Test("Los años con libros más el actual, del más reciente al más antiguo")
    func years() {
        #expect(AnnualSummary.years(in: records, currentYear: 2027, calendar: testCalendar) == [2027, 2026, 2025])
        #expect(AnnualSummary.years(in: [], currentYear: 2026, calendar: testCalendar) == [2026])
    }

    @Test("Fechas en español, sin depender del idioma del sistema")
    func spanishDates() {
        let date = makeDate(year: 2026, month: 11, day: 26)

        #expect(SpanishDate.long(date, calendar: testCalendar) == "26 de noviembre de 2026")
        #expect(SpanishDate.short(date, calendar: testCalendar) == "26 nov")
        #expect(SpanishDate.monthName(1) == "Enero")
        #expect(SpanishDate.monthName(13) == "")
    }
}

/// O4 Resumen anual: el plugin. Apunta las fechas de fin con los avisos del núcleo.
@Suite("Plugin: AnnualSummaryPlugin (O4)", .serialized)
final class AnnualSummaryPluginTests {
    static let suiteName = "BookAppTests.AnnualSummaryPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    /// La biblioteca (con un espía) y el plugin registrado en su registro, como en la app.
    func makePlugin(books: [Book] = [], storage: SpyFinishRecordStorageProvider = SpyFinishRecordStorageProvider())
        async -> (AnnualSummaryPlugin, BookListViewModel) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = AnnualSummaryPlugin(library: library, storageProvider: storage, defaults: defaults,
                                         calendar: testCalendar, registry: registry)
        await plugin.loadRecords()
        registry.register(plugin)
        return (plugin, library)
    }

    var currentYear: Int { testCalendar.component(.year, from: Date()) }

    @Test("Carga las fechas guardadas")
    func loadsSavedRecords() async {
        let book = Book(title: "Dune", status: .terminado)
        let date = makeDate(year: 2025, month: 6, day: 1)
        let storage = SpyFinishRecordStorageProvider(recordsToLoad: [FinishRecord(bookID: book.id, finishedAt: date)])

        let (plugin, _) = await makePlugin(books: [book], storage: storage)

        #expect(plugin.finishDate(for: book.id) == date)
    }

    @Test("Al terminar un libro apunta la fecha de hoy; si deja de estar terminado, la quita")
    func statusChangesUpdateTheDate() async throws {
        let book = Book(title: "Dune", status: .leyendo)
        let (plugin, library) = await makePlugin(books: [book])

        library.advanceStatus(id: book.id)          // Leyendo → Terminado
        let finishedAt = try #require(plugin.finishDate(for: book.id))
        #expect(testCalendar.component(.year, from: finishedAt) == currentYear)
        #expect(plugin.summary.entries.map(\.book.id) == [book.id])

        library.advanceStatus(id: book.id)          // Terminado → Pendiente
        #expect(plugin.finishDate(for: book.id) == nil)
    }

    @Test("Cambiar el estado en el detalle también cuenta")
    func detailEditCounts() async {
        let book = Book(title: "Dune")
        let (plugin, library) = await makePlugin(books: [book])

        var edited = book
        edited.status = .terminado
        library.updateBook(edited)

        #expect(plugin.finishDate(for: book.id) != nil)
    }

    @Test("Al borrar un libro se borra su fecha")
    func deletingRemovesTheDate() async {
        let book = Book(title: "Dune", status: .terminado)
        let (plugin, library) = await makePlugin(books: [book])
        plugin.setFinishDate(makeDate(year: 2026, month: 2, day: 2), for: book.id)

        library.removeBook(id: book.id)

        #expect(plugin.records.isEmpty)
    }

    @Test("Cambiar la fecha a mano deja una sola por libro, y se guarda")
    func setFinishDateReplacesAndSaves() async {
        let book = Book(title: "Dune", status: .terminado)
        let storage = SpyFinishRecordStorageProvider()
        let (plugin, _) = await makePlugin(books: [book], storage: storage)
        let second = makeDate(year: 2026, month: 5, day: 5)

        plugin.setFinishDate(makeDate(year: 2026, month: 4, day: 4), for: book.id)
        plugin.setFinishDate(second, for: book.id)
        await plugin.lastSave?.value

        #expect(plugin.records == [FinishRecord(bookID: book.id, finishedAt: second)])
        #expect(storage.savedLists.last == plugin.records)
    }

    @Test("Los terminados sin fecha (de antes del resumen) se cuentan aparte")
    func booksWithoutDate() async {
        let withDate = Book(title: "Con fecha", status: .terminado)
        let withoutDate = Book(title: "Sin fecha", status: .terminado)
        let reading = Book(title: "Leyendo", status: .leyendo)
        let (plugin, _) = await makePlugin(books: [withDate, withoutDate, reading])

        plugin.setFinishDate(Date(), for: withDate.id)

        #expect(plugin.booksWithoutDate.map(\.title) == ["Sin fecha"])
    }

    @Test("El resumen usa las páginas (F1) y las valoraciones (F4) de la biblioteca")
    func summaryUsesLibraryData() async {
        let book = Book(title: "Dune", status: .terminado)
        let (plugin, library) = await makePlugin(books: [book])
        library.updateProgress(ReadingProgress(bookID: book.id, totalPages: 600, currentPage: 600))
        library.updateReviews([BookReview(bookID: book.id, userName: "Tú", rating: 5)], for: book.id)
        plugin.setFinishDate(makeDate(year: 2026, month: 7, day: 7), for: book.id)

        plugin.selectedYear = 2026

        #expect(plugin.summary.pagesRead == 600)
        #expect(plugin.summary.bestRated?.rating == 5)
    }

    @Test("Moverse entre los años que tienen libros")
    func moveBetweenYears() async {
        let book2024 = Book(title: "A", status: .terminado)
        let book2022 = Book(title: "B", status: .terminado)
        let (plugin, _) = await makePlugin(books: [book2024, book2022])
        plugin.setFinishDate(makeDate(year: 2024, month: 1, day: 1), for: book2024.id)
        plugin.setFinishDate(makeDate(year: 2022, month: 1, day: 1), for: book2022.id)

        #expect(plugin.years == [currentYear, 2024, 2022])
        #expect(plugin.selectedYear == currentYear)
        #expect(!plugin.canMoveToNextYear)

        plugin.moveYear(by: -1)
        #expect(plugin.selectedYear == 2024)       // salta los años sin libros
        plugin.moveYear(by: -1)
        #expect(plugin.selectedYear == 2022)
        #expect(!plugin.canMoveToPreviousYear)
        plugin.moveYear(by: -1)                    // no hay más: se queda
        #expect(plugin.selectedYear == 2022)
    }

    @Test("Sin otras originales en el registro, no hay cifras extra (gasto, sagas)")
    func noExtrasWithoutOtherPlugins() async {
        let (plugin, _) = await makePlugin()

        #expect(plugin.extras.isEmpty)
    }

    @Test("El ajuste «Mostrar resumen anual» se guarda y apaga la pantalla")
    func settingHidesScreen() async {
        let (plugin, _) = await makePlugin()
        #expect(plugin.isEnabled)

        plugin.showSummary = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showAnnualSummary") as? Bool == false)
    }
}
#endif
