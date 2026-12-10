#if Exportacion
import Foundation

/// O9 Exportación: formatos disponibles (grupo OR: CSV y/o Markdown).
enum ExportFormat: String, CaseIterable, Identifiable {
    case csv = "CSV"
    case markdown = "Markdown"

    var id: String { rawValue }
    var filename: String { self == .csv ? "bibliogo-biblioteca.csv" : "bibliogo-biblioteca.md" }
}

/// Instantánea de un libro para exportar sin acoplar al ViewModel.
struct ExportBookItem {
    let title: String
    let author: String?
    let status: ReadingStatus
    let currentPage: Int?
    let totalPages: Int?
    let averageRating: Double?
    let categories: [String]
}

/// O9 Exportación: genera CSV (RFC 4180) y Markdown, y los guarda en Documentos.
enum LibraryExporter {
    static func generate(_ format: ExportFormat, items: [ExportBookItem]) -> String {
        switch format {
        case .csv:      return makeCSV(items: items)
        case .markdown: return makeMarkdown(items: items)
        }
    }

    static func makeCSV(items: [ExportBookItem]) -> String {
        let header = "Titulo,Autor,Estado,PaginasActuales,PaginasTotales,Valoracion,Categorias"
        let rows = items.map { item in
            [
                csvEscape(item.title),
                csvEscape(item.author ?? ""),
                csvEscape(item.status.rawValue),
                item.currentPage.map(String.init) ?? "",
                item.totalPages.map(String.init) ?? "",
                item.averageRating.map { String(format: "%.1f", $0) } ?? "",
                csvEscape(item.categories.joined(separator: "; "))
            ].joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\n") + "\n"
    }

    static func makeMarkdown(items: [ExportBookItem]) -> String {
        let done = items.filter { $0.status == .terminado }.count
        let reading = items.filter { $0.status == .leyendo }.count
        let pending = items.filter { $0.status == .pendiente }.count
        var lines = [
            "# Mi Biblioteca — BiblioGo",
            "",
            "- **Total:** \(items.count) · **Terminados:** \(done) · **Leyendo:** \(reading) · **Pendientes:** \(pending)",
            ""
        ]
        guard !items.isEmpty else { return (lines + ["_La biblioteca está vacía._"]).joined(separator: "\n") + "\n" }
        lines += ["| Título | Autor | Estado | Progreso | Valoración | Categorías |", "|---|---|---|---|---|---|"]
        for item in items {
            let prog = (item.currentPage != nil && (item.totalPages ?? 0) > 0)
                ? "\(item.currentPage!)/\(item.totalPages!)" : "—"
            let rating = item.averageRating.map { String(format: "%.1f", $0) } ?? "—"
            let cats = item.categories.isEmpty ? "—" : mdEscape(item.categories.joined(separator: ", "))
            lines.append("| \(mdEscape(item.title)) | \(mdEscape(item.author ?? "—")) | \(item.status.rawValue) | \(prog) | \(rating) | \(cats) |")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// - Parameter directory: dónde guardar. nil: la carpeta Documentos del usuario.
    ///   Las pruebas le pasan una carpeta temporal, para no tocar los datos de verdad.
    static func save(content: String, format: ExportFormat, directory: URL? = nil) throws -> URL {
        let docs = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        let url = docs.appendingPathComponent(format.filename)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func csvEscape(_ s: String) -> String {
        s.contains(",") || s.contains("\"") || s.contains("\n") ? "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\"" : s
    }

    private static func mdEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "|", with: "\\|").replacingOccurrences(of: "\n", with: " ")
    }
}
#endif
