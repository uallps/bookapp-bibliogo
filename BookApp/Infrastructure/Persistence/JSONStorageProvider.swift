import Foundation

/// Guarda los libros en books.json, en la carpeta Documentos del usuario.
final class JSONStorageProvider: StorageProvider {
    private let file: JSONFile

    /// - Parameter directory: dónde guardar. nil: la carpeta Documentos del usuario.
    ///   Las pruebas le pasan una carpeta temporal, para no tocar los datos de verdad.
    init(filename: String = "books.json", directory: URL? = nil) {
        file = JSONFile(filename, directory: directory)
    }

    func loadBooks() async throws -> [Book] {
        try file.load([Book].self)
    }

    func saveBooks(books: [Book]) async throws {
        try file.save(books)
    }
}
