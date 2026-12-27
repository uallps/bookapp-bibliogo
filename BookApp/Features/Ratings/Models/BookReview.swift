#if Valoraciones
import Foundation

/// F4 Valoraciones y reseñas: puntuación de 1 a 5 estrellas y reseña personal.
/// Va aparte de Book y se enlaza por `bookID`, así el Core no depende de F4.
struct BookReview: Identifiable, Codable, Equatable {
    var id: UUID
    var bookID: UUID
    /// Nombre de quien escribe la valoración (otro usuario o el propio usuario).
    var userName: String
    /// Puntuación de 1 a 5 estrellas.
    var rating: Int
    /// Texto de la reseña o comentario opcional.
    var comment: String
    /// Fecha de publicación de la valoración.
    var date: Date
    /// Indica si la valoración fue creada por el usuario actual de la app.
    var isUserReview: Bool

    init(
        id: UUID = UUID(),
        bookID: UUID,
        userName: String,
        rating: Int,
        comment: String = "",
        date: Date = Date(),
        isUserReview: Bool = false
    ) {
        self.id = id
        self.bookID = bookID
        self.userName = userName
        self.rating = max(1, min(5, rating))
        self.comment = comment
        self.date = date
        self.isUserReview = isUserReview
    }
}

extension [BookReview] {
    /// Modifica una valoración propia: la puntuación, la reseña y el nombre. Conserva su id
    /// y su fecha. Las de otros lectores no se pueden modificar.
    mutating func edit(id: UUID, userName: String, rating: Int, comment: String) {
        guard let index = firstIndex(where: { $0.id == id }), self[index].isUserReview else { return }
        let review = self[index]
        // Se crea con el init, que mantiene la puntuación entre 1 y 5.
        self[index] = BookReview(id: review.id, bookID: review.bookID, userName: userName,
                                 rating: rating, comment: comment, date: review.date, isUserReview: true)
    }
}
#endif
