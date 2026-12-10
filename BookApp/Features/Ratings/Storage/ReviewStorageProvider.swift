#if Valoraciones
import Foundation

/// F4 Valoraciones: dónde guarda el plugin las valoraciones de los libros.
protocol ReviewStorageProvider {
    func loadReviews() async throws -> [BookReview]
    func saveReviews(_ reviews: [BookReview]) async throws
}

/// Guarda las valoraciones en su propio fichero, reviews.json, junto a books.json.
final class JSONReviewStorageProvider: ReviewStorageProvider {
    private let file: JSONFile

    /// - Parameter directory: dónde guardar. nil: la carpeta Documentos (las pruebas usan una temporal).
    init(filename: String = "reviews.json", directory: URL? = nil) {
        file = JSONFile(filename, directory: directory)
    }

    func loadReviews() async throws -> [BookReview] {
        try file.load([BookReview].self)
    }

    func saveReviews(_ reviews: [BookReview]) async throws {
        try file.save(reviews)
    }
}
#endif
