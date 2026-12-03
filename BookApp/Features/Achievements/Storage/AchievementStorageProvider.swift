#if Logros
import Foundation

/// Dónde guarda el plugin los logros desbloqueados. Mismo patrón que `ReadingQueueStorageProvider`.
protocol AchievementStorageProvider {
    func loadAchievements() async throws -> AchievementData
    func saveAchievements(_ data: AchievementData) async throws
}

/// Guarda los logros desbloqueados en su propio fichero, `achievements.json`, junto a `books.json`.
final class JSONAchievementStorageProvider: AchievementStorageProvider {
    private let fileURL: URL

    init(filename: String = "achievements.json") {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        fileURL = documents.appendingPathComponent(filename)
    }

    func loadAchievements() async throws -> AchievementData {
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(AchievementData.self, from: data)
    }

    func saveAchievements(_ data: AchievementData) async throws {
        let encoded = try JSONEncoder().encode(data)
        // La carpeta Documentos no existe en todos los sistemas (por ejemplo, un Linux mínimo).
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoded.write(to: fileURL)
    }
}
#endif
