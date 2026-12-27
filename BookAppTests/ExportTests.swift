#if Exportacion
import Foundation
import Testing
@testable import BookApp

/// O9 Exportación: generación de CSV y Markdown. Lógica pura: instantáneas de entrada, texto de salida.
@Suite("Exportación: LibraryExporter")
struct LibraryExporterTests {

    @Test("Genera CSV con cabecera, progreso, valoración y categorías")
    func makesCSVWithAllFields() {
        let item = ExportBookItem(
            title: "Dune",
            author: "Frank Herbert",
            status: .leyendo,
            currentPage: 120,
            totalPages: 600,
            averageRating: 4.5,
            categories: ["Ciencia ficción", "Clásicos"]
        )

        let csv = LibraryExporter.makeCSV(items: [item])

        #expect(csv == """
            Titulo,Autor,Estado,PaginasActuales,PaginasTotales,Valoracion,Categorias
            Dune,Frank Herbert,Leyendo,120,600,4.5,Ciencia ficción; Clásicos\n
            """)
    }

    @Test("En CSV escapa comas, comillas dobles y saltos de línea (RFC 4180)")
    func escapesCSVSpecialCharacters() {
        let item = ExportBookItem(
            title: "Guerra y paz, tomo 1",
            author: "Lev \"León\" Tolstói",
            status: .terminado,
            currentPage: nil,
            totalPages: nil,
            averageRating: nil,
            categories: ["Novela,\nhistórica"]
        )

        let csv = LibraryExporter.makeCSV(items: [item])
        let expected = "Titulo,Autor,Estado,PaginasActuales,PaginasTotales,Valoracion,Categorias\n"
            + "\"Guerra y paz, tomo 1\",\"Lev \"\"León\"\" Tolstói\",Terminado,,,,\"Novela,\nhistórica\"\n"

        #expect(csv == expected)
    }

    @Test("Un CSV sin libros lleva solo la cabecera")
    func emptyCSVHasOnlyHeader() {
        let csv = LibraryExporter.makeCSV(items: [])

        #expect(csv == "Titulo,Autor,Estado,PaginasActuales,PaginasTotales,Valoracion,Categorias\n")
    }

    @Test("Genera Markdown con resumen de estados, tabla y escape de barras y saltos de línea")
    func makesMarkdownTable() {
        let items = [
            ExportBookItem(
                title: "Dune | Edición",
                author: "Frank\nHerbert",
                status: .terminado,
                currentPage: 600,
                totalPages: 600,
                averageRating: 4.5,
                categories: ["Ciencia ficción", "Clásicos"]
            ),
            ExportBookItem(
                title: "Klara y el Sol",
                author: nil,
                status: .leyendo,
                currentPage: 50,
                totalPages: 0,
                averageRating: nil,
                categories: []
            ),
            ExportBookItem(
                title: "El infinito en un junco",
                author: "Irene Vallejo",
                status: .pendiente,
                currentPage: nil,
                totalPages: 456,
                averageRating: nil,
                categories: ["Ensayo"]
            ),
        ]

        let md = LibraryExporter.makeMarkdown(items: items)

        #expect(md.contains("# Mi Biblioteca — BiblioGo"))
        #expect(md.contains("- **Total:** 3 · **Terminados:** 1 · **Leyendo:** 1 · **Pendientes:** 1"))
        #expect(md.contains("| Dune \\| Edición | Frank Herbert | Terminado | 600/600 | 4.5 | Ciencia ficción, Clásicos |"))
        #expect(md.contains("| Klara y el Sol | — | Leyendo | — | — | — |"))
        #expect(md.contains("| El infinito en un junco | Irene Vallejo | Pendiente | — | — | Ensayo |"))
    }

    @Test("En Markdown, una biblioteca vacía muestra el aviso y no genera tabla")
    func emptyMarkdown() {
        let md = LibraryExporter.makeMarkdown(items: [])

        #expect(md.contains("- **Total:** 0 · **Terminados:** 0 · **Leyendo:** 0 · **Pendientes:** 0"))
        #expect(md.contains("_La biblioteca está vacía._"))
        #expect(!md.contains("| Título |"))
    }

    @Test("generate elige el formato y cada formato tiene su nombre de fichero")
    func generateAndFilenames() {
        let items = [ExportBookItem(title: "Dune", author: nil, status: .pendiente,
                                    currentPage: nil, totalPages: nil, averageRating: nil, categories: [])]

        #expect(LibraryExporter.generate(.csv, items: items) == LibraryExporter.makeCSV(items: items))
        #expect(LibraryExporter.generate(.markdown, items: items) == LibraryExporter.makeMarkdown(items: items))
        #expect(ExportFormat.csv.filename == "bibliogo-biblioteca.csv")
        #expect(ExportFormat.markdown.filename == "bibliogo-biblioteca.md")
    }

    @Test("Guardar crea la carpeta si falta y escribe el fichero con el contenido exacto")
    func saveWritesFileInDirectory() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let target = directory.appendingPathComponent("Exportados")
        let content = LibraryExporter.makeCSV(items: [])

        let url = try LibraryExporter.save(content: content, format: .csv, directory: target)

        #expect(url == target.appendingPathComponent("bibliogo-biblioteca.csv"))
        #expect(try String(contentsOf: url, encoding: .utf8) == content)
    }
}

/// O9 Exportación: el plugin. Recoge los libros y, de quien los guarde, sus páginas,
/// valoraciones y categorías (aquí, dobles de esos contratos), y exporta en una carpeta
/// temporal sin tocar la carpeta Documentos del usuario.
@Suite("Plugin: ExportPlugin (O9)", .serialized)
final class ExportPluginTests {
    static let suiteName = "BookAppTests.ExportPlugin"
    let defaults: UserDefaults
    /// Los datos de otras características, con dobles de sus contratos.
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

    /// Crea el plugin con la biblioteca sobre un espía, un doble de las categorías y una
    /// carpeta temporal de salida.
    func makePlugin(books: [Book] = [], directory: URL? = nil)
        async -> (ExportPlugin, BookListViewModel, FakeCategoryProvider) {
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let categories = FakeCategoryProvider()
        let plugin = ExportPlugin(
            library: library,
            categories: categories,
            registry: registry,
            defaults: defaults,
            exportDirectory: directory
        )
        return (plugin, library, categories)
    }

    @Test("Por defecto selecciona CSV; se puede elegir CSV, Markdown, ambos o ninguno")
    func formatSelection() async {
        let (plugin, _, _) = await makePlugin()
        #expect(plugin.selectedFormats == [.csv])
        #expect(plugin.canExport)

        plugin.includeMarkdown = true
        #expect(plugin.selectedFormats == [.csv, .markdown])
        #expect(plugin.canExport)

        plugin.includeCSV = false
        #expect(plugin.selectedFormats == [.markdown])
        #expect(plugin.canExport)

        plugin.includeMarkdown = false
        #expect(plugin.selectedFormats.isEmpty)
        #expect(!plugin.canExport)
    }

    @Test("Sin ningún formato seleccionado, avisa del error y no exporta nada")
    func exportWithoutFormatsShowsError() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (plugin, _, _) = await makePlugin(directory: directory)
        plugin.includeCSV = false
        plugin.includeMarkdown = false

        plugin.export()

        #expect(plugin.isError)
        #expect(plugin.statusMessage == "Selecciona al menos un formato (CSV o Markdown).")
        #expect(plugin.lastExportedURLs.isEmpty)
    }

    @Test("Exportar escribe CSV y Markdown con las páginas, las categorías y la valoración")
    func exportWritesBothFormatsWithLibraryData() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let dune = Book(title: "Dune", author: "Frank Herbert", status: .leyendo)
        let (plugin, library, categories) = await makePlugin(books: [dune], directory: directory)
        _ = library
        pages.setPages(current: 120, total: 600, for: dune.id)
        ratings.averages[dune.id] = 5
        categories.assignCategory(named: "Ciencia ficción", to: dune.id)
        plugin.includeCSV = true
        plugin.includeMarkdown = true

        plugin.export()

        #expect(!plugin.isError)
        #expect(plugin.lastExportedURLs.map(\.lastPathComponent) == [
            "bibliogo-biblioteca.csv",
            "bibliogo-biblioteca.md",
        ])
        #expect(plugin.statusMessage == "Exportado: bibliogo-biblioteca.csv, bibliogo-biblioteca.md")
        #expect(plugin.lastPreview.contains("CSV"))
        #expect(plugin.lastPreview.contains("Markdown"))

        let csvText = try String(contentsOf: plugin.lastExportedURLs[0], encoding: .utf8)
        #expect(csvText.contains("Dune,Frank Herbert,Leyendo,120,600,5.0,Ciencia ficción"))

        let mdText = try String(contentsOf: plugin.lastExportedURLs[1], encoding: .utf8)
        #expect(mdText.contains("| Dune | Frank Herbert | Leyendo | 120/600 | 5.0 | Ciencia ficción |"))
    }

    @Test("Si falla al guardar el fichero, marca el error y avisa")
    func exportFailureSetsError() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // Un fichero normal en vez de carpeta: createDirectory / write falla.
        let blockingFile = directory.appendingPathComponent("no-es-carpeta")
        try "x".write(to: blockingFile, atomically: true, encoding: .utf8)
        let (plugin, _, _) = await makePlugin(books: [Book(title: "Dune")], directory: blockingFile)

        plugin.export()

        #expect(plugin.isError)
        #expect(plugin.statusMessage?.hasPrefix("Error al exportar:") == true)
        #expect(plugin.lastExportedURLs.isEmpty)
    }

    @Test("Refleja los cambios de la biblioteca al borrar libros o cambiar su estado")
    func reflectsLibraryChanges() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let dune = Book(title: "Dune", status: .pendiente)
        let klara = Book(title: "Klara y el Sol", status: .leyendo)
        let (plugin, library, _) = await makePlugin(books: [dune, klara], directory: directory)
        #expect(plugin.bookCount == 2)

        library.advanceStatus(id: dune.id)      // Pendiente → Leyendo
        library.removeBook(id: klara.id)
        plugin.export()

        #expect(plugin.bookCount == 1)
        let csvText = try String(contentsOf: try #require(plugin.lastExportedURLs.first), encoding: .utf8)
        #expect(csvText.contains("Dune,,Leyendo"))
        #expect(!csvText.contains("Klara y el Sol"))
    }

    @Test("El ajuste «Mostrar exportación» se guarda y quita la pantalla de la barra lateral")
    func settingHidesScreen() async {
        let (plugin, _, _) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.screenTitle == "Exportar")

        plugin.showExport = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showExport") as? Bool == false)
        let registry = PluginRegistry()
        registry.register(plugin)
        #expect(registry.screens().isEmpty)
    }
}

/// Con F3, F1 y F4 de verdad en el producto: la exportación encuentra sus datos por sus
/// contratos, sin nombrarlas.
#if Progreso && Valoraciones && Categorias
@Suite("Exportación con las características comunes de verdad", .serialized)
final class ExportWithCommonFeaturesTests {
    @Test("Exporta las páginas de F1, la media de F4 y las categorías de F3")
    func exportsRealCommonData() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let defaults = makeDefaults("BookAppTests.ExportWithCommonFeatures")
        defer { defaults.removePersistentDomain(forName: "BookAppTests.ExportWithCommonFeatures") }
        let dune = Book(title: "Dune", author: "Frank Herbert", status: .leyendo)
        let registry = PluginRegistry()
        let progress = ProgressPlugin(storageProvider: SpyProgressStorageProvider(progressToLoad: []), defaults: defaults)
        let ratings = RatingsPlugin(storageProvider: SpyReviewStorageProvider(reviewsToLoad: []), defaults: defaults)
        let categories = CategoryPlugin(storageProvider: SpyCategoryStorageProvider(), defaults: defaults)
        await progress.loadProgress()
        await ratings.loadReviews()
        await categories.loadCategories()
        registry.register(progress)
        registry.register(ratings)
        registry.register(categories)
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [dune]), registry: registry)
        let plugin = ExportPlugin(library: library, categories: categories, registry: registry,
                                  defaults: defaults, exportDirectory: directory)
        progress.setPages(current: 120, total: 600, for: dune.id)
        ratings.addRating(5, comment: "", for: dune.id)
        categories.assignCategory(named: "Ciencia ficción", to: dune.id)

        plugin.export()

        let csvText = try String(contentsOf: try #require(plugin.lastExportedURLs.first), encoding: .utf8)
        #expect(csvText.contains("Dune,Frank Herbert,Leyendo,120,600,5.0,Ciencia ficción"))
    }
}
#endif
#endif
