#if Importacion
import Foundation
import Testing
@testable import BookApp

/// O3 Importación: el lector de CSV. Lógica pura: texto de entrada, filas de salida.
@Suite("Importación: CSVParser")
struct CSVParserTests {

    @Test("Separa filas y campos")
    func simpleRows() {
        #expect(CSVParser.parse("a,b,c\n1,2,3") == [["a", "b", "c"], ["1", "2", "3"]])
    }

    @Test("Entre comillas, una coma, una comilla doble (\"\") o un salto de línea son parte del campo")
    func quotedFields() {
        let text = "Titulo,Autor\n\"Guerra y paz, tomo 1\",\"Lev \"\"León\"\" Tolstói\"\n\"Dos\nlíneas\",X"

        #expect(CSVParser.parse(text) == [
            ["Titulo", "Autor"],
            ["Guerra y paz, tomo 1", "Lev \"León\" Tolstói"],
            ["Dos\nlíneas", "X"],
        ])
    }

    @Test("Acepta saltos de línea de Windows, la marca BOM y filas vacías")
    func windowsFiles() {
        let text = "\u{FEFF}Titulo,Autor\r\nDune,Frank Herbert\r\n\r\n,\r\nKlara y el Sol,Kazuo Ishiguro\r\n"

        #expect(CSVParser.parse(text) == [
            ["Titulo", "Autor"],
            ["Dune", "Frank Herbert"],
            ["Klara y el Sol", "Kazuo Ishiguro"],
        ])
    }

    @Test("Detecta el punto y coma de las hojas de cálculo en español")
    func semicolonSeparator() {
        #expect(CSVParser.detectSeparator(in: "Titulo;Autor\nDune;Frank Herbert") == ";")
        #expect(CSVParser.detectSeparator(in: "Titulo,Autor;Otro") == ",")
        #expect(CSVParser.parse("Titulo;Autor\nDune;Frank Herbert") == [["Titulo", "Autor"], ["Dune", "Frank Herbert"]])
    }

    @Test("Un texto vacío no tiene filas")
    func emptyText() {
        #expect(CSVParser.parse("").isEmpty)
    }
}

/// O3 Importación: de filas a libros, con sus avisos. Tampoco toca la biblioteca.
@Suite("Importación: LibraryImporter")
struct LibraryImporterTests {
    static let header = "Titulo,Autor,Estado,PaginasActuales,PaginasTotales,Valoracion,Categorias"

    @Test("Lee el CSV de Exportar: estado, páginas, valoración y categorías")
    func readsExportFormat() throws {
        let csv = Self.header + "\nDune,Frank Herbert,Leyendo,120,600,4.5,Ciencia ficción; Clásicos\n"

        let preview = LibraryImporter.preview(csv: csv, existingBooks: [])

        let dune = try #require(preview.candidates.first)
        #expect(preview.candidates.count == 1)
        #expect(preview.issues.isEmpty)
        #expect(dune.line == 2)
        #expect(dune.title == "Dune")
        #expect(dune.author == "Frank Herbert")
        #expect(dune.status == .leyendo)
        #expect(dune.currentPage == 120)
        #expect(dune.totalPages == 600)
        #expect(dune.rating == 4.5)
        #expect(dune.categories == ["Ciencia ficción", "Clásicos"])
        #expect(!dune.isDuplicate)
    }

    @Test("Las columnas se buscan por nombre: otro orden, sin tildes o en mayúsculas, y pueden faltar")
    func columnsByName() throws {
        let csv = "ESTADO;Título\nterminado;Klara y el Sol\n"

        let preview = LibraryImporter.preview(csv: csv, existingBooks: [])

        let klara = try #require(preview.candidates.first)
        #expect(klara.title == "Klara y el Sol")
        #expect(klara.status == .terminado)
        #expect(klara.author == nil)
        #expect(klara.totalPages == nil)
        #expect(klara.categories.isEmpty)
    }

    @Test("Sin cabecera con «Titulo», no importa nada y lo explica")
    func requiresTitleColumn() {
        let preview = LibraryImporter.preview(csv: "Nombre,Autor\nDune,Frank Herbert", existingBooks: [])

        #expect(preview.candidates.isEmpty)
        #expect(preview.issues.map(\.line) == [1])
    }

    @Test("Un fichero vacío no importa nada y lo explica")
    func emptyFile() {
        let preview = LibraryImporter.preview(csv: "", existingBooks: [])

        #expect(preview.candidates.isEmpty)
        #expect(preview.issues.first?.message == "El fichero está vacío.")
    }

    @Test("Corrige o avisa de los datos que no valen, sin perder el libro")
    func fixesBadData() throws {
        let csv = Self.header + "\n"
            + ",Sin título,,,,,\n"                              // fila 2: se omite
            + "Dune,,Abandonado,,,,\n"                          // fila 3: estado desconocido
            + "Klara y el Sol,,Leyendo,900,300,\"4,6\",\n"     // fila 4: página > total; coma decimal
            + "El infinito en un junco,,,-5,0,mucho,\n"         // fila 5: valoración no válida

        let preview = LibraryImporter.preview(csv: csv, existingBooks: [])

        #expect(preview.candidates.map(\.title) == ["Dune", "Klara y el Sol", "El infinito en un junco"])
        #expect(preview.issues.map(\.line) == [2, 3, 4, 5])

        let dune = preview.candidates[0]
        #expect(dune.status == .pendiente)

        let klara = preview.candidates[1]
        #expect(klara.currentPage == 300)
        #expect(klara.rating == 4.6)

        let junco = preview.candidates[2]
        #expect(junco.currentPage == 0)         // nunca negativa
        #expect(junco.totalPages == nil)        // 0 páginas: no se sabe
        #expect(junco.rating == nil)
    }

    @Test("La valoración siempre queda entre 1 y 5", arguments: [("0.5", 1.0), ("3", 3.0), ("7", 5.0)])
    func ratingIsClamped(text: String, expected: Double) throws {
        let csv = "Titulo,Valoracion\nDune," + text

        let candidate = try #require(LibraryImporter.preview(csv: csv, existingBooks: []).candidates.first)

        #expect(candidate.rating == expected)
    }

    @Test("Marca como duplicados los libros que ya están (sin distinguir mayúsculas, tildes ni espacios)")
    func detectsDuplicates() {
        let existing = [Book(title: "Dune", author: "Frank Herbert")]
        let csv = "Titulo,Autor\n"
            + " dune ,FRANK HERBERT\n"            // ya está en la biblioteca
            + "Klara y el Sol,Kazuo Ishiguro\n"   // nuevo
            + "Klara y el sol,Kazuo Ishiguro\n"   // repetido en el propio fichero
            + "Dune,Otro autor\n"                 // mismo título, otro autor: es otro libro

        let preview = LibraryImporter.preview(csv: csv, existingBooks: existing)

        #expect(preview.candidates.map(\.isDuplicate) == [true, false, true, false])
        #expect(preview.newBooks.map(\.title) == ["Klara y el Sol", "Dune"])
        #expect(preview.duplicates.count == 2)
    }

    @Test("Normaliza para comparar: sin espacios en los extremos, minúsculas y sin tildes")
    func normalization() {
        #expect(LibraryImporter.normalized("  Título ÉPICO ") == "titulo epico")
        #expect(LibraryImporter.key(title: "Dune", author: nil) == LibraryImporter.key(title: "DUNE ", author: ""))
    }

#if Exportacion
    // Con O9 en el producto: lo que exporta la exportación se puede volver a importar.
    @Test("Importa lo que genera Exportar (O9), comillas y comas incluidas")
    func importsWhatExportGenerates() throws {
        let item = ExportBookItem(title: "Guerra y paz, tomo 1", author: "Lev \"León\" Tolstói",
                                  status: .terminado, currentPage: 500, totalPages: 500,
                                  averageRating: 4.0, categories: ["Novela", "Clásicos"])
        let csv = LibraryExporter.makeCSV(items: [item])

        let candidate = try #require(LibraryImporter.preview(csv: csv, existingBooks: []).candidates.first)

        #expect(candidate.title == item.title)
        #expect(candidate.author == item.author)
        #expect(candidate.status == .terminado)
        #expect(candidate.totalPages == 500)
        #expect(candidate.rating == 4.0)
        #expect(candidate.categories == ["Novela", "Clásicos"])
    }
#endif
}

/// O3 Importación: el plugin. Lee un fichero de verdad (en una carpeta temporal) y
/// añade los libros a una biblioteca con un espía, con sus datos de F1, F3 y F4.
@Suite("Plugin: ImportPlugin (O3)", .serialized)
final class ImportPluginTests {
    static let suiteName = "BookAppTests.ImportPlugin"
    let defaults: UserDefaults
    /// Quien guarda las páginas y las valoraciones: dobles de sus contratos.
    let registry = PluginRegistry()
    let pages = FakePageProvider()
    let ratings = FakeRatingProvider()

    init() {
        defaults = makeDefaults(Self.suiteName)
        registry.register(pages)
        registry.register(ratings)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    /// El plugin, con la biblioteca (espía) y un doble de las categorías, que requiere.
    func makePlugin(books: [Book] = []) async -> (ImportPlugin, BookListViewModel, FakeCategoryProvider) {
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let categories = FakeCategoryProvider()
        let plugin = ImportPlugin(library: library, categories: categories, defaults: defaults, registry: registry)
        return (plugin, library, categories)
    }

    /// Escribe el CSV en una carpeta temporal y devuelve su ruta.
    func writeCSV(_ text: String, in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent("biblioteca.csv")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test("Leer el fichero prepara la vista previa sin tocar la biblioteca")
    func previewDoesNotChangeLibrary() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, library, _) = await makePlugin()
        let url = try writeCSV("Titulo\nDune\nKlara y el Sol\n", in: directory)

        plugin.loadPreview(from: url)

        #expect(plugin.preview?.newBooks.count == 2)
        #expect(plugin.previewFileName == "biblioteca.csv")
        #expect(library.books.isEmpty)
    }

    @Test("Importar añade los libros nuevos con sus páginas, su valoración y sus categorías")
    func importAddsBooksWithTheirData() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let existing = Book(title: "Dune", author: "Frank Herbert")
        let (plugin, library, categories) = await makePlugin(books: [existing])
        let csv = LibraryImporterTests.header + "\n"
            + "Dune,Frank Herbert,Terminado,,,,\n"
            + "Klara y el Sol,Kazuo Ishiguro,Leyendo,120,300,4.4,Novela; Favoritos\n"
            + "El infinito en un junco,Irene Vallejo,Terminado,,456,,\n"
        plugin.loadPreview(from: try writeCSV(csv, in: directory))

        plugin.importPreview()

        #expect(library.books.map(\.title) == ["Dune", "Klara y el Sol", "El infinito en un junco"])
        // Dune ya estaba: no se duplica ni cambia.
        #expect(library.books[0] == existing)

        let klara = library.books[1]
        #expect(klara.status == .leyendo)
        #expect(pages.pages(for: klara.id)?.current == 120)
        #expect(pages.pages(for: klara.id)?.total == 300)
        // La media 4,4 se guarda como una valoración propia de 4 estrellas.
        #expect(ratings.added.map(\.stars) == [4])
        #expect(ratings.added.first?.bookID == klara.id)
        #expect(ratings.added.first?.comment == "Importada (media 4.4)")
        #expect(categories.categoryNames(for: klara.id) == ["Novela", "Favoritos"])

        // Terminado con total y sin página actual: se da por leído entero.
        let junco = library.books[2]
        #expect(pages.pages(for: junco.id)?.current == 456)
        #expect(ratings.averageRating(for: junco.id) == nil)

        #expect(plugin.preview == nil)
        #expect(plugin.statusMessage == "Importados 2 libros (1 libro ya estaba y se ha omitido).")
        #expect(!plugin.isError)
        #expect(plugin.importedCount == 2)
    }

    @Test("El contador de importados suma cada importación y no cambia al leer otro fichero")
    func importedCountAccumulates() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, _, _) = await makePlugin()

        plugin.loadPreview(from: try writeCSV("Titulo\nA\nB\n", in: directory))
        plugin.importPreview()
        plugin.loadPreview(from: try writeCSV("Titulo\nC\n", in: directory))
        plugin.importPreview()
        plugin.loadPreview(from: try writeCSV("Titulo\nA\n", in: directory))     // ya está: no suma

        #expect(plugin.importedCount == 3)
    }

    @Test("Los libros importados se guardan de una sola vez")
    func importSavesOnce() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = SpyStorageProvider()
        let library = await makeViewModel(storage: storage, registry: registry)
        await library.lastSave?.value
        let plugin = ImportPlugin(library: library, categories: FakeCategoryProvider(), defaults: defaults, registry: registry)
        plugin.loadPreview(from: try writeCSV("Titulo\nA\nB\nC\n", in: directory))
        let before = storage.savedBooks.count

        plugin.importPreview()
        await library.lastSave?.value

        #expect(storage.savedBooks.count == before + 1)
        #expect(storage.savedBooks.last?.map(\.title) == ["A", "B", "C"])
    }

    @Test("Si todos están ya, no importa nada y lo dice")
    func everythingDuplicated() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, library, _) = await makePlugin(books: [Book(title: "Dune")])
        plugin.loadPreview(from: try writeCSV("Titulo\nDune\n", in: directory))

        plugin.importPreview()

        #expect(library.books.count == 1)
        #expect(plugin.isError)
        #expect(plugin.statusMessage == "Todos los libros del fichero ya están en tu biblioteca.")
        #expect(plugin.importedCount == 0)
    }

    @Test("Meta «Nueva estantería»: se consigue al importar y no se pierde al leer otro fichero")
    func importMilestone() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, _, _) = await makePlugin()
        #expect(plugin.milestones.first?.current == 0)

        plugin.loadPreview(from: try writeCSV("Titulo\nDune\n", in: directory))
        plugin.importPreview()
        #expect(plugin.milestones.first?.current == 1)

        plugin.loadPreview(from: try writeCSV("Titulo\nOtro\n", in: directory))
        #expect(plugin.milestones.map(\.id) == ["o3_first_import"])
        #expect(plugin.milestones.first?.current == 1)
    }

    @Test("Si el fichero no existe, avisa del error y no hay vista previa")
    func missingFile() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, _, _) = await makePlugin()

        plugin.loadPreview(from: directory.appendingPathComponent("no-existe.csv"))

        #expect(plugin.preview == nil)
        #expect(plugin.isError)
        #expect(plugin.statusMessage?.hasPrefix("No se ha podido leer no-existe.csv") == true)
    }

    @Test("Cancelar descarta la vista previa")
    func cancel() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, library, _) = await makePlugin()
        plugin.loadPreview(from: try writeCSV("Titulo\nDune\n", in: directory))

        plugin.cancelPreview()
        plugin.importPreview()      // sin vista previa no hace nada

        #expect(plugin.preview == nil)
        #expect(library.books.isEmpty)
    }

    @Test("El ajuste «Mostrar importación» se guarda y quita la pantalla de la barra lateral")
    func settingHidesScreen() async {
        let (plugin, _, _) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.screenTitle == "Importar")

        plugin.showImport = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showImport") as? Bool == false)
        let registry = PluginRegistry()
        registry.register(plugin)
        #expect(registry.screens().isEmpty)
    }

    @Test("Textos con el número de libros", arguments: [(1, "1 libro"), (0, "0 libros"), (3, "3 libros")])
    func booksText(count: Int, expected: String) async {
        let (plugin, _, _) = await makePlugin()

        #expect(plugin.booksText(count) == expected)
    }
}
#endif
