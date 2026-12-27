#if Exportacion
import SwiftUI
import Observation

/// Plugin de O9 Exportación (OR: CSV y/o Markdown).
@Observable
final class ExportPlugin: ViewPlugin {
    /// «Exportación requiere Categorías» (la restricción del modelo): cada libro se exporta
    /// con sus categorías.
    /// El registro crea antes el plugin de categorías y no carga un producto que no lo lleve.
    static var requires: [FeaturePlugin.Type] { [CategoryPlugin.self] }

    let name = "Exportación"

    var includeCSV = true
    var includeMarkdown = false

    /// El ajuste «Mostrar exportación». Es del plugin, no de AppConfig.
    var showExport: Bool {
        didSet {
            defaults.set(showExport, forKey: Self.showExportKey)
            defaults.synchronize()
        }
    }

    private(set) var lastExportedURLs: [URL] = []
    private(set) var lastPreview = ""
    private(set) var statusMessage: String?
    private(set) var isError = false

    @ObservationIgnored private let library: BookListViewModel
    /// Las categorías (requeridas): exporta las de cada libro.
    @ObservationIgnored private let categories: any CategoryProvider
    /// Donde busca, al exportar, quién guarda las páginas y las valoraciones (si el producto lo lleva).
    @ObservationIgnored private let registry: PluginRegistry
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let exportDirectory: URL?

    private static let showExportKey = "showExport"

    init(library: BookListViewModel, categories: any CategoryProvider, registry: PluginRegistry = .shared,
         defaults: UserDefaults = .standard, exportDirectory: URL? = nil) {
        self.library = library
        self.categories = categories
        self.registry = registry
        self.defaults = defaults
        self.exportDirectory = exportDirectory
        showExport = defaults.object(forKey: Self.showExportKey) as? Bool ?? true
    }

    /// El que usa el registro al cargar el manifiesto: el plugin de categorías ya está
    /// creado, porque lo ha declarado en `requires`.
    convenience init(context: PluginContext) {
        guard let categoryPlugin = context.plugin(CategoryPlugin.self) else {
            fatalError("La exportación requiere el plugin de categorías")
        }
        self.init(library: context.library, categories: categoryPlugin, registry: context.registry)
    }

    var bookCount: Int { library.books.count }

    var selectedFormats: [ExportFormat] {
        (includeCSV ? [.csv] : []) + (includeMarkdown ? [.markdown] : [])
    }

    var canExport: Bool { !selectedFormats.isEmpty }

    func export() {
        guard canExport else {
            isError = true
            statusMessage = "Selecciona al menos un formato (CSV o Markdown)."
            return
        }
        // Quién guarda las páginas y las valoraciones, si el producto lo lleva: la
        // exportación no sabe qué característica es (`PageProvider`, `RatingProvider`).
        let pages = registry.provider(PageProvider.self)
        let ratings = registry.provider(RatingProvider.self)
        let items = library.books.map { book in
            let bookPages = pages?.pages(for: book.id)
            return ExportBookItem(
                title: book.title, author: book.author, status: book.status,
                currentPage: bookPages?.current, totalPages: bookPages?.total,
                averageRating: ratings?.averageRating(for: book.id),
                categories: categories.categoryNames(for: book.id)
            )
        }
        do {
            var urls: [URL] = []
            var previews: [String] = []
            for format in selectedFormats {
                let content = LibraryExporter.generate(format, items: items)
                let url = try LibraryExporter.save(content: content, format: format, directory: exportDirectory)
                urls.append(url)
                previews.append("— \(format.rawValue) (\(url.lastPathComponent)) —\n\(content)")
            }
            lastExportedURLs = urls
            lastPreview = previews.joined(separator: "\n")
            isError = false
            statusMessage = "Exportado: \(urls.map(\.lastPathComponent).joined(separator: ", "))"
        } catch {
            isError = true
            statusMessage = "Error al exportar: \(error.localizedDescription)"
        }
    }

    // MARK: - ViewPlugin

    var isEnabled: Bool { showExport }

    func bookRowView(for book: Book) -> EmptyView { EmptyView() }
    func bookDetailView(for book: Book) -> EmptyView { EmptyView() }

    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar exportación",
            subtitle: "Exportar la biblioteca a CSV y Markdown",
            systemImage: screenSystemImage,
            isOn: Binding(
                get: { self.showExport },
                set: { self.showExport = $0 }
            )
        )
    }

    func libraryView() -> EmptyView { EmptyView() }

    var screenTitle: String? { "Exportar" }
    var screenSystemImage: String { "square.and.arrow.up" }

    func screenView() -> some View {
        ExportView(plugin: self)
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension ExportPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        return [
            Milestone(id: "o9_first_export", title: "Copia de seguridad",
                      description: "Exporta tu biblioteca a CSV o Markdown.",
                      systemImage: "square.and.arrow.up.fill", target: 1, current: lastExportedURLs.isEmpty ? 0 : 1),
        ]
    }
}
#endif
