#if Exportacion
import SwiftUI
import Observation

/// Plugin de O9 Exportación (OR: CSV y/o Markdown).
@Observable
final class ExportPlugin: ViewPlugin {
    let name = "Exportación"

    var includeCSV = true
    var includeMarkdown = false

    private(set) var lastExportedURLs: [URL] = []
    private(set) var lastPreview = ""
    private(set) var statusMessage: String?
    private(set) var isError = false

    @ObservationIgnored private let library: BookListViewModel

    init(library: BookListViewModel) {
        self.library = library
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
        let categoryPlugin = PluginRegistry.shared.plugins.compactMap { $0 as? CategoryPlugin }.first
        let items = library.books.map { book in
            let p = library.progress(for: book.id)
            let avg = library.averageRating(for: book.id)
            let cats = categoryPlugin?.categories(for: book.id).map(\.name) ?? []
            return ExportBookItem(
                title: book.title, author: book.author, status: book.status,
                currentPage: p?.currentPage, totalPages: p?.totalPages,
                averageRating: avg, categories: cats
            )
        }
        do {
            var urls: [URL] = []
            var previews: [String] = []
            for format in selectedFormats {
                let content = LibraryExporter.generate(format, items: items)
                let url = try LibraryExporter.save(content: content, format: format)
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

    func bookRowView(for book: Book) -> EmptyView { EmptyView() }
    func bookDetailView(for book: Book) -> EmptyView { EmptyView() }
    func settingsView() -> EmptyView { EmptyView() }
    func libraryView() -> EmptyView { EmptyView() }

    var screenTitle: String? { "Exportar" }
    var screenSystemImage: String { "square.and.arrow.up" }

    func screenView() -> some View {
        ExportView(plugin: self)
    }
}
#endif
