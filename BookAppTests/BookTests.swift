import Foundation
import Testing
@testable import BookApp

/// Pruebas de los modelos del núcleo: lógica pura, sin vistas ni disco.
@Suite("Modelos del núcleo")
struct BookTests {

    @Test("El botón de estado da la vuelta: Pendiente → Leyendo → Terminado → Pendiente",
          arguments: [
            (ReadingStatus.pendiente, ReadingStatus.leyendo),
            (.leyendo, .terminado),
            (.terminado, .pendiente),
          ])
    func nextStatus(current: ReadingStatus, expected: ReadingStatus) {
        #expect(current.next == expected)
    }

    @Test("Un libro nuevo está pendiente y no tiene autor")
    func newBookDefaults() {
        let book = Book(title: "Dune")

        #expect(book.status == .pendiente)
        #expect(book.author == nil)
    }

    @Test("Un libro se guarda en JSON y se vuelve a leer igual")
    func bookRoundTrip() throws {
        let book = Book(title: "Dune", author: "Frank Herbert", status: .leyendo)

        let data = try JSONEncoder().encode(book)
        let decoded = try JSONDecoder().decode(Book.self, from: data)

        #expect(decoded == book)
    }

    @Test("El estado se guarda con su texto («Leyendo»), como lo leen la exportación y la importación")
    func statusIsStoredAsText() throws {
        let data = try JSONEncoder().encode(Book(title: "Dune", status: .leyendo))
        let json = try #require(String(data: data, encoding: .utf8))

        #expect(json.contains("\"Leyendo\""))
    }

    // MARK: - F1 Progreso

    @Test("Porcentaje leído")
    func progressPercentage() {
        // (páginas totales, página actual, porcentaje esperado)
        let cases = [
            (456, 120, 26),     // 120 * 100 / 456 = 26,3 → 26
            (100, 100, 100),
            (100, 0, 0),
            (100, 150, 100),    // pasar del total no da más del 100 %
            (0, 10, 0),         // sin total no hay porcentaje
        ]
        for (totalPages, currentPage, expected) in cases {
            let progress = ReadingProgress(bookID: UUID(), totalPages: totalPages, currentPage: currentPage)

            #expect(progress.percentage == expected, "\(currentPage) de \(totalPages)")
        }
    }

    // MARK: - F4 Valoraciones

    @Test("La valoración siempre queda entre 1 y 5 estrellas", arguments: [
        (0, 1), (1, 1), (3, 3), (5, 5), (9, 5),
    ])
    func ratingIsClamped(rating: Int, expected: Int) {
        let review = BookReview(bookID: UUID(), userName: "Tú", rating: rating)

        #expect(review.rating == expected)
    }

    // MARK: - F5 Estadísticas

    @Test("Cuenta los libros por estado y el porcentaje terminado")
    func statistics() {
        let books = [
            Book(title: "A"),
            Book(title: "B", status: .leyendo),
            Book(title: "C", status: .terminado),
            Book(title: "D", status: .terminado),
        ]

        let statistics = BookStatistics(books: books)

        #expect(statistics.totalBooks == 4)
        #expect(statistics.count(for: .pendiente) == 1)
        #expect(statistics.count(for: .leyendo) == 1)
        #expect(statistics.count(for: .terminado) == 2)
        #expect(statistics.completionPercentage == 50)
    }

    @Test("Sin libros, los porcentajes son 0 (no se divide entre 0)")
    func statisticsWithoutBooks() {
        let statistics = BookStatistics(books: [])

        #expect(statistics.totalBooks == 0)
        #expect(statistics.percentage(for: .leyendo) == 0)
    }
}
