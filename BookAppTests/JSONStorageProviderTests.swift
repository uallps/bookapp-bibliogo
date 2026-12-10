import Foundation
import Testing
@testable import BookApp

/// Pruebas del almacenamiento JSON. Escriben ficheros de verdad, pero en una
/// carpeta temporal: nunca en Documentos.
@Suite("Almacenamiento: JSONStorageProvider")
struct JSONStorageProviderTests {

    @Test("Los libros que se guardan se vuelven a leer igual")
    func savedBooksCanBeLoaded() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let books = [Book(title: "A"), Book(title: "B", author: "Autora", status: .terminado)]

        try await JSONStorageProvider(directory: directory).saveBooks(books: books)
        // Otro proveedor sobre la misma carpeta: como al cerrar y abrir la app.
        let loaded = try await JSONStorageProvider(directory: directory).loadBooks()

        #expect(loaded == books)
    }

    @Test("El progreso, las notas y las valoraciones van cada uno en su fichero")
    func featureDataGoesToItsOwnFiles() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let bookID = UUID()
        let progress = [ReadingProgress(bookID: bookID, totalPages: 300, currentPage: 42)]
        var note = BookNote(bookID: bookID, kind: .quote, text: "Una cita", page: 12)
        note.createdAt = Date(timeIntervalSinceReferenceDate: 0)      // fecha exacta, sin decimales
        let review = BookReview(bookID: bookID, userName: "Tú", rating: 4, comment: "Bien",
                                date: Date(timeIntervalSinceReferenceDate: 86_400), isUserReview: true)
        let storage = JSONStorageProvider(directory: directory)

        try await storage.saveProgress(progress: progress)
        try await storage.saveNotes(notes: [note])
        try await storage.saveReviews(reviews: [review])
        let reopened = JSONStorageProvider(directory: directory)

        #expect(try await reopened.loadProgress() == progress)
        #expect(try await reopened.loadNotes() == [note])
        #expect(try await reopened.loadReviews() == [review])
        for file in ["progress.json", "notes.json", "reviews.json"] {
            #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(file).path))
        }
    }

    @Test("Si aún no hay fichero, cargar lanza un error (y el ViewModel se queda con los de ejemplo)")
    func loadingWithoutFileThrows() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        await #expect(throws: (any Error).self) {
            try await JSONStorageProvider(directory: directory).loadBooks()
        }
    }

    @Test("Si la carpeta no existe, guardar la crea")
    func savingCreatesFolder() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let missingFolder = directory.appendingPathComponent("Documentos")

        try await JSONStorageProvider(directory: missingFolder).saveBooks(books: [Book(title: "A")])

        #expect(FileManager.default.fileExists(atPath: missingFolder.appendingPathComponent("books.json").path))
    }

    @Test("El ViewModel con el almacenamiento de verdad: lo que se cambia sigue ahí al volver a abrir")
    func viewModelPersistsAcrossLaunches() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = BookListViewModel(storageProvider: JSONStorageProvider(directory: directory), registry: PluginRegistry())
        await first.loadBooks()
        first.addBook()
        await first.lastSave?.value

        let second = BookListViewModel(storageProvider: JSONStorageProvider(directory: directory), registry: PluginRegistry())
        await second.loadBooks()

        #expect(second.books == first.books)
        #expect(second.books.last?.title == "Libro nuevo")
    }
}
