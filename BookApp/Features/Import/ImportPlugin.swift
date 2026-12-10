#if Importacion
import SwiftUI
import Observation

/// Plugin de O3 Importación (trait `Importacion`).
/// Lee un CSV de la biblioteca (el mismo formato que el de la exportación), enseña una
/// vista previa (libros nuevos, duplicados y avisos) y, al confirmar, añade los libros
/// con su estado, sus categorías y, si el producto los guarda, sus páginas y su valoración.
/// Como plugin de vista aporta su pantalla «Importar» y su ajuste.
@Observable
final class ImportPlugin: ViewPlugin {
    /// «Importación requiere Categorías» (la restricción del modelo): crea y enlaza las
    /// categorías de los libros importados. El registro crea antes el plugin de categorías
    /// y no carga un producto que no lo lleve.
    static var requires: [FeaturePlugin.Type] { [CategoryPlugin.self] }

    let name = "Importación"

    /// Ruta del fichero en Linux y Windows, donde no hay selector de ficheros.
    var filePath: String
    /// Lo que se importaría con el último fichero leído. nil: aún no se ha leído ninguno.
    private(set) var preview: ImportPreview?
    /// Nombre del último fichero leído, para la pantalla.
    private(set) var previewFileName = ""
    private(set) var statusMessage: String?
    private(set) var isError = false
    /// Libros importados desde que se abrió la app. Lo usa su meta «Nueva estantería»: un
    /// dato estable, en lugar del texto del mensaje, que cambia al leer otro fichero.
    private(set) var importedCount = 0

    /// El ajuste «Mostrar importación». Es del plugin, no de AppConfig.
    var showImport: Bool {
        didSet {
            defaults.set(showImport, forKey: Self.showImportKey)
            // En Linux y Windows, UserDefaults escribe en disco más tarde: lo forzamos ya.
            defaults.synchronize()
        }
    }

    @ObservationIgnored private let library: BookListViewModel
    /// Las categorías (requeridas): las crea y las enlaza a los libros importados.
    @ObservationIgnored private let categories: any CategoryProvider
    @ObservationIgnored private let defaults: UserDefaults
    /// Donde busca, al importar, quién guarda las páginas y las valoraciones (si el producto lo lleva).
    @ObservationIgnored private let registry: PluginRegistry

    private static let showImportKey = "showImport"

    init(library: BookListViewModel, categories: any CategoryProvider,
         defaults: UserDefaults = .standard, registry: PluginRegistry = .shared) {
        self.library = library
        self.categories = categories
        self.defaults = defaults
        self.registry = registry
        filePath = LibraryImporter.defaultURL.path
        showImport = defaults.object(forKey: Self.showImportKey) as? Bool ?? true
    }

    /// El que usa el registro al cargar el manifiesto: el plugin de categorías ya está
    /// creado, porque lo ha declarado en `requires`.
    convenience init(context: PluginContext) {
        guard let categoryPlugin = context.plugin(CategoryPlugin.self) else {
            fatalError("La importación requiere el plugin de categorías")
        }
        self.init(library: context.library, categories: categoryPlugin, registry: context.registry)
    }

    // MARK: - Leer y vista previa

    /// Lee el CSV y prepara la vista previa. No cambia la biblioteca.
    func loadPreview(from url: URL) {
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let result = LibraryImporter.preview(csv: text, existingBooks: library.books)
            preview = result
            previewFileName = url.lastPathComponent
            isError = result.candidates.isEmpty
            statusMessage = result.candidates.isEmpty
                ? "No hay libros que importar en " + url.lastPathComponent + "."
                : nil
        } catch {
            preview = nil
            isError = true
            statusMessage = "No se ha podido leer " + url.lastPathComponent
                + ". ¿Existe el fichero? Puedes crearlo desde Exportar."
            print("No se ha podido leer el CSV: \(error)")
        }
    }

    /// Lee el fichero de la ruta escrita (Linux y Windows) o, si está vacía, el de la exportación.
    func loadPreviewFromPath() {
        let path = filePath.trimmingCharacters(in: .whitespacesAndNewlines)
        loadPreview(from: path.isEmpty ? LibraryImporter.defaultURL : URL(fileURLWithPath: path))
    }

    /// Lee el CSV que deja la exportación en Documentos.
    func loadPreviewFromExport() {
        loadPreview(from: LibraryImporter.defaultURL)
    }

    func cancelPreview() {
        preview = nil
        statusMessage = nil
        isError = false
    }

    // MARK: - Importar

    /// Añade a la biblioteca los libros nuevos de la vista previa (los duplicados se omiten).
    func importPreview() {
        guard let preview else { return }
        let candidates = preview.newBooks
        guard !candidates.isEmpty else {
            isError = true
            statusMessage = "Todos los libros del fichero ya están en tu biblioteca."
            return
        }

        // Quién guarda las páginas y las valoraciones, si el producto lo lleva: el importador
        // no sabe qué característica es (`PageProvider`, `RatingProvider`).
        let pages = registry.provider(PageProvider.self)
        let ratings = registry.provider(RatingProvider.self)
        var newBooks: [Book] = []
        for candidate in candidates {
            let book = Book(title: candidate.title, author: candidate.author, status: candidate.status)
            newBooks.append(book)

            // Las páginas, si se conoce el total y el producto guarda páginas.
            if let total = candidate.totalPages {
                pages?.setPages(
                    current: candidate.currentPage ?? (candidate.status == .terminado ? total : 0),
                    total: total,
                    for: book.id
                )
            }
            // La media exportada pasa a ser una valoración propia (si el producto las guarda).
            if let rating = candidate.rating {
                ratings?.addRating(Int(rating.rounded()),
                                   comment: "Importada (media " + String(format: "%.1f", rating) + ")",
                                   for: book.id)
            }
            // Las categorías: se crean las que no existan y se enlazan.
            for name in candidate.categories {
                categories.assignCategory(named: name, to: book.id)
            }
        }
        // Antes de añadirlos: quien observe la biblioteca (los logros) ya ve el contador.
        importedCount += newBooks.count
        // Todos los libros de una vez: la biblioteca se guarda una sola vez.
        library.books.append(contentsOf: newBooks)

        let skipped = preview.duplicates.count
        let skippedText: String
        switch skipped {
        case 0: skippedText = "."
        case 1: skippedText = " (1 libro ya estaba y se ha omitido)."
        default: skippedText = " (" + booksText(skipped) + " ya estaban y se han omitido)."
        }
        statusMessage = "Importados " + booksText(newBooks.count) + skippedText
        isError = false
        self.preview = nil
    }

    /// "1 libro", "3 libros".
    func booksText(_ count: Int) -> String {
        count == 1 ? "1 libro" : String(count) + " libros"
    }

    // MARK: - ViewPlugin

    var isEnabled: Bool { showImport }

    func bookRowView(for book: Book) -> EmptyView { EmptyView() }
    func bookDetailView(for book: Book) -> EmptyView { EmptyView() }
    func libraryView() -> EmptyView { EmptyView() }

    var screenTitle: String? { "Importar" }
    var screenSystemImage: String { "square.and.arrow.down" }

    func screenView() -> some View {
        ImportView(plugin: self)
    }

    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar importación",
            subtitle: "Añadir libros desde un CSV como el que genera Exportar",
            systemImage: "square.and.arrow.down",
            isOn: Binding(
                get: { self.showImport },
                set: { self.showImport = $0 }
            )
        )
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension ImportPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        return [
            Milestone(id: "o3_first_import", title: "Nueva estantería",
                      description: "Importa libros desde un fichero CSV.",
                      systemImage: "square.and.arrow.down.fill", target: 1, current: importedCount > 0 ? 1 : 0),
        ]
    }
}
#endif
