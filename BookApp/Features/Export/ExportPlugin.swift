#if Exportacion
import SwiftUI
import Observation

/// Plugin de O9 Exportación (OR: CSV y/o Markdown).
@Observable
final class ExportPlugin: NavigationPlugin {
    let name = "Exportación"
    let navigationID = "exportar"
    let title = "Exportar"
    let appleIcon = "square.and.arrow.up"
    let openUIIcon = "square.and.arrow.up"

    var includeCSV = true
    var includeMarkdown = false

    private(set) var lastExportedURLs: [URL] = []
    private(set) var lastPreview = ""
    private(set) var statusMessage: String?
    private(set) var isError = false

    var selectedFormats: [ExportFormat] {
        (includeCSV ? [.csv] : []) + (includeMarkdown ? [.markdown] : [])
    }

    var canExport: Bool { !selectedFormats.isEmpty }

    func makeDestination(viewModel: BookListViewModel) -> AnyView {
        AnyView(ExportView(plugin: self, viewModel: viewModel))
    }

    func export(
        books: [Book],
        progress: [ReadingProgress],
        reviews: [BookReview],
        categoriesForBook: (UUID) -> [String]
    ) {
        guard canExport else {
            isError = true
            statusMessage = "Selecciona al menos un formato (CSV o Markdown)."
            return
        }
        let items = books.map { book in
            let p = progress.first { $0.bookID == book.id }
            let r = reviews.filter { $0.bookID == book.id }
            let avg = r.isEmpty ? nil : Double(r.reduce(0) { $0 + $1.rating }) / Double(r.count)
            return ExportBookItem(
                title: book.title, author: book.author, status: book.status,
                currentPage: p?.currentPage, totalPages: p?.totalPages,
                averageRating: avg, categories: categoriesForBook(book.id)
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
}
#endif
