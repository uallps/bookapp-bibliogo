#if Progreso
import Foundation

/// F1 Progreso: dónde guarda el plugin el progreso de los libros.
protocol ProgressStorageProvider {
    func loadProgress() async throws -> [ReadingProgress]
    func saveProgress(_ progress: [ReadingProgress]) async throws
}

/// Guarda el progreso en su propio fichero, progress.json, junto a books.json.
final class JSONProgressStorageProvider: ProgressStorageProvider {
    private let file: JSONFile

    /// - Parameter directory: dónde guardar. nil: la carpeta Documentos (las pruebas usan una temporal).
    init(filename: String = "progress.json", directory: URL? = nil) {
        file = JSONFile(filename, directory: directory)
    }

    func loadProgress() async throws -> [ReadingProgress] {
        try file.load([ReadingProgress].self)
    }

    func saveProgress(_ progress: [ReadingProgress]) async throws {
        try file.save(progress)
    }
}
#endif
