import Foundation
import Testing
@testable import BookApp

/// Persistencia del Core, XOR en el modelo: JSON o SwiftData (este, solo en Apple).
@Suite("Persistencia: StorageType")
struct StorageTypeTests {

    @Test("JSON está en todos los sistemas; SwiftData, solo donde existe")
    func availableOptions() {
#if canImport(SwiftData)
        #expect(StorageType.allCases == [.json, .swiftData])
#else
        #expect(StorageType.allCases == [.json])
#endif
    }

    @Test("Cada opción da su almacenamiento")
    func providers() {
        #expect(StorageType.json.makeProvider() is JSONStorageProvider)
#if canImport(SwiftData)
        #expect(StorageType.swiftData.makeProvider() is SwiftDataStorageProvider)
#endif
    }
}

#if canImport(SwiftData)
/// SwiftData (solo en Apple): un almacén en memoria para cada prueba.
@Suite("Persistencia: SwiftDataStorageProvider")
struct SwiftDataStorageProviderTests {

    @Test("Los libros que se guardan se vuelven a leer igual y en el mismo orden")
    func roundTrip() async throws {
        let storage = SwiftDataStorageProvider(inMemory: true)
        let books = [
            Book(title: "B", author: "Autora", status: .leyendo),
            Book(title: "A"),
            Book(title: "C", status: .terminado),
        ]

        try await storage.saveBooks(books: books)

        #expect(try await storage.loadBooks() == books)
    }

    @Test("Guardar otra lista actualiza, añade y borra lo que haga falta")
    func updatesAndDeletes() async throws {
        let storage = SwiftDataStorageProvider(inMemory: true)
        var dune = Book(title: "Dune")
        let klara = Book(title: "Klara y el Sol")
        try await storage.saveBooks(books: [dune, klara])

        dune.status = .terminado
        let nuevo = Book(title: "Nuevo")
        try await storage.saveBooks(books: [nuevo, dune])

        #expect(try await storage.loadBooks() == [nuevo, dune])
    }

    @Test("Un almacén vacío no tiene libros")
    func emptyStore() async throws {
        #expect(try await SwiftDataStorageProvider(inMemory: true).loadBooks().isEmpty)
    }
}
#endif
