import Foundation
import Testing
@testable import BookApp

/// Pruebas del modelo del Core: lógica pura, sin vistas ni disco. Las de los modelos de
/// cada característica van en el fichero de pruebas de su plugin.
@Suite("Modelo del Core")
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
}
