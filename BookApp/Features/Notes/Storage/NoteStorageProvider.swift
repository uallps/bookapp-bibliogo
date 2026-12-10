#if Notas
import Foundation

/// F2 Notas y citas: dónde guarda el plugin las notas de los libros.
protocol NoteStorageProvider {
    func loadNotes() async throws -> [BookNote]
    func saveNotes(_ notes: [BookNote]) async throws
}

/// Guarda las notas en su propio fichero, notes.json, junto a books.json.
final class JSONNoteStorageProvider: NoteStorageProvider {
    private let file: JSONFile

    /// - Parameter directory: dónde guardar. nil: la carpeta Documentos (las pruebas usan una temporal).
    init(filename: String = "notes.json", directory: URL? = nil) {
        file = JSONFile(filename, directory: directory)
    }

    func loadNotes() async throws -> [BookNote] {
        try file.load([BookNote].self)
    }

    func saveNotes(_ notes: [BookNote]) async throws {
        try file.save(notes)
    }
}
#endif
