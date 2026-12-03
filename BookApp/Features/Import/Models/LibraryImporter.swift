#if Importacion
import Foundation

/// Un libro leído del CSV, listo para añadirse a la biblioteca.
struct ImportCandidate: Identifiable {
    let id = UUID()
    /// Fila del fichero (la cabecera es la 1), para los avisos.
    let line: Int
    let title: String
    let author: String?
    let status: ReadingStatus
    let currentPage: Int?
    let totalPages: Int?
    /// Valoración media exportada (1.0 - 5.0).
    let rating: Double?
    let categories: [String]
    /// Ya hay un libro con el mismo título y autor (en la biblioteca o antes en el fichero).
    let isDuplicate: Bool
}

/// Un aviso sobre una fila: se omitió o se importó con algún dato corregido.
struct ImportIssue: Identifiable {
    let id = UUID()
    let line: Int
    let message: String
}

/// Lo que se importaría: se enseña antes de tocar la biblioteca.
struct ImportPreview {
    let candidates: [ImportCandidate]
    let issues: [ImportIssue]

    /// Los que se añadirán.
    var newBooks: [ImportCandidate] { candidates.filter { !$0.isDuplicate } }
    /// Los que se omiten porque ya están.
    var duplicates: [ImportCandidate] { candidates.filter(\.isDuplicate) }
}

/// O3 Importación: convierte el CSV de la exportación (O9) en libros.
/// Es lógica pura, sin interfaz ni ViewModel, para poder probarla sola.
///
/// Formato (el que genera Exportar): primera fila de cabecera con
/// `Titulo,Autor,Estado,PaginasActuales,PaginasTotales,Valoracion,Categorias`.
/// Solo `Titulo` es obligatoria; las columnas se buscan por nombre (sin distinguir
/// mayúsculas ni tildes), así que pueden venir en otro orden o faltar.
enum LibraryImporter {
    /// El mismo fichero que guarda la exportación en Documentos.
    static let defaultFilename = "bibliogo-biblioteca.csv"

    /// Ruta por defecto: Documentos/bibliogo-biblioteca.csv.
    static var defaultURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documents.appendingPathComponent(defaultFilename)
    }

    /// Columnas que entiende el importador (nombre normalizado).
    private enum Column: String, CaseIterable {
        case title = "titulo"
        case author = "autor"
        case status = "estado"
        case currentPage = "paginasactuales"
        case totalPages = "paginastotales"
        case rating = "valoracion"
        case categories = "categorias"
    }

    static func preview(csv: String, existingBooks: [Book]) -> ImportPreview {
        let rows = CSVParser.parse(csv)
        guard let header = rows.first else {
            return ImportPreview(candidates: [], issues: [ImportIssue(line: 1, message: "El fichero está vacío.")])
        }

        // Posición de cada columna conocida en la cabecera.
        var positions: [Column: Int] = [:]
        for (index, name) in header.enumerated() {
            if let column = Column(rawValue: normalized(name).replacingOccurrences(of: " ", with: "")) {
                positions[column] = index
            }
        }
        guard positions[.title] != nil else {
            return ImportPreview(candidates: [], issues: [ImportIssue(
                line: 1,
                message: "La primera fila debe ser la cabecera, con al menos la columna «Titulo» (como el CSV de Exportar)."
            )])
        }

        var seen = Set(existingBooks.map { key(title: $0.title, author: $0.author) })
        var candidates: [ImportCandidate] = []
        var issues: [ImportIssue] = []

        for (offset, row) in rows.dropFirst().enumerated() {
            let line = offset + 2
            func value(_ column: Column) -> String {
                guard let position = positions[column], position < row.count else { return "" }
                return row[position].trimmingCharacters(in: .whitespacesAndNewlines)
            }

            let title = value(.title)
            guard !title.isEmpty else {
                issues.append(ImportIssue(line: line, message: "Sin título: se omite la fila."))
                continue
            }
            let authorText = value(.author)
            let author = authorText.isEmpty ? nil : authorText

            var status = ReadingStatus.pendiente
            let statusText = value(.status)
            if !statusText.isEmpty {
                if let match = ReadingStatus.allCases.first(where: { normalized($0.rawValue) == normalized(statusText) }) {
                    status = match
                } else {
                    issues.append(ImportIssue(line: line, message: "Estado «" + statusText + "» desconocido: se importa como Pendiente."))
                }
            }

            let totalPages = Int(value(.totalPages)).flatMap { $0 > 0 ? $0 : nil }
            var currentPage = Int(value(.currentPage)).map { max(0, $0) }
            if let current = currentPage, let total = totalPages, current > total {
                currentPage = total
                issues.append(ImportIssue(line: line, message: "La página actual pasaba del total: se deja en la última."))
            }

            var rating: Double?
            let ratingText = value(.rating).replacingOccurrences(of: ",", with: ".")
            if !ratingText.isEmpty {
                if let number = Double(ratingText), number > 0 {
                    rating = min(5, max(1, number))
                } else {
                    issues.append(ImportIssue(line: line, message: "Valoración «" + ratingText + "» no válida: no se importa."))
                }
            }

            let categories = value(.categories)
                .split(separator: ";")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }

            let bookKey = key(title: title, author: author)
            let isDuplicate = seen.contains(bookKey)
            seen.insert(bookKey)

            candidates.append(ImportCandidate(
                line: line,
                title: title,
                author: author,
                status: status,
                currentPage: currentPage,
                totalPages: totalPages,
                rating: rating,
                categories: categories,
                isDuplicate: isDuplicate
            ))
        }
        return ImportPreview(candidates: candidates, issues: issues)
    }

    /// Título y autor normalizados: así «Dune» y «dune » cuentan como el mismo libro.
    static func key(title: String, author: String?) -> String {
        normalized(title) + "|" + normalized(author ?? "")
    }

    /// Sin espacios en los extremos, en minúsculas y sin tildes.
    static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .lowercased()
    }
}
#endif
