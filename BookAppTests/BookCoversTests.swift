#if Portadas
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de las portadas (O7): no toca el disco y apunta todo lo que se guarda o borra.
final class SpyCoverStorageProvider: CoverStorageProvider {
    var entriesToLoad: [BookCoverEntry]
    var imagesToLoad: [String: Data]
    var failsOnLoad = false
    var failsOnSaveImage = false

    private(set) var savedEntryLists: [[BookCoverEntry]] = []
    private(set) var savedImages: [(bookID: UUID, data: Data, filename: String)] = []
    private(set) var deletedFilenames: [String] = []

    init(entriesToLoad: [BookCoverEntry] = [], imagesToLoad: [String: Data] = [:]) {
        self.entriesToLoad = entriesToLoad
        self.imagesToLoad = imagesToLoad
    }

    func loadEntries() async throws -> [BookCoverEntry] {
        if failsOnLoad { throw SimulatedError() }
        return entriesToLoad
    }

    func saveEntries(_ entries: [BookCoverEntry]) async throws {
        savedEntryLists.append(entries)
    }

    func saveImageData(_ data: Data, for bookID: UUID) throws -> String {
        if failsOnSaveImage { throw SimulatedError() }
        let filename = "\(bookID.uuidString).jpg"
        imagesToLoad[filename] = data
        savedImages.append((bookID: bookID, data: data, filename: filename))
        return filename
    }

    func loadImageData(filename: String) -> Data? {
        imagesToLoad[filename]
    }

    func deleteImage(filename: String) {
        imagesToLoad.removeValue(forKey: filename)
        deletedFilenames.append(filename)
    }
}

/// O7 Foto de la portada: carga, guardado local y reacción al borrado de libros (sin red).
@Suite("Plugin: BookCoversPlugin (O7)", .serialized)
final class BookCoversPluginTests {
    /// La biblioteca (con un espía) y el plugin registrado en su registro, como en la app.
    func makePlugin(
        books: [Book] = [],
        storage: SpyCoverStorageProvider = SpyCoverStorageProvider()
    ) async -> (BookCoversPlugin, BookListViewModel) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = BookCoversPlugin(storageProvider: storage)
        await plugin.loadCovers()
        registry.register(plugin)
        return (plugin, library)
    }

    @Test("Carga las portadas y sus imágenes guardadas")
    func loadsSavedCovers() async {
        let book = Book(title: "Dune", author: "Frank Herbert")
        let filename = "\(book.id.uuidString).jpg"
        let imageBytes = Data([0xFF, 0xD8, 0xFF, 0xE0])
        let entry = BookCoverEntry(
            bookID: book.id,
            title: book.title,
            author: book.author,
            localFilename: filename,
            remoteURL: nil,
            isCustom: true
        )
        let storage = SpyCoverStorageProvider(entriesToLoad: [entry], imagesToLoad: [filename: imageBytes])

        let (plugin, _) = await makePlugin(books: [book], storage: storage)

        #expect(plugin.entry(for: book.id) == entry)
        #expect(plugin.imageData(for: book.id) == imageBytes)
    }

    @Test("Si falta el fichero de imagen en disco, conserva la entrada sin imagen")
    func loadsEntryWithoutImageFile() async {
        let book = Book(title: "Dune")
        let entry = BookCoverEntry(
            bookID: book.id,
            title: book.title,
            author: nil,
            localFilename: "missing.jpg"
        )
        let storage = SpyCoverStorageProvider(entriesToLoad: [entry])

        let (plugin, _) = await makePlugin(books: [book], storage: storage)

        #expect(plugin.entry(for: book.id) == entry)
        #expect(plugin.imageData(for: book.id) == nil)
    }

    @Test("Sin fichero de índice previo, empieza vacío sin fallar")
    func handlesMissingIndexOnLoad() async {
        let storage = SpyCoverStorageProvider()
        storage.failsOnLoad = true

        let (plugin, _) = await makePlugin(storage: storage)

        #expect(plugin.entries.isEmpty)
        #expect(plugin.imageDataByBookID.isEmpty)
    }

    @Test("Guardar una portada guarda la imagen, actualiza la entrada y persiste el índice")
    func setCoverSavesImageAndEntry() async {
        let book = Book(title: "Klara y el Sol", author: "Kazuo Ishiguro")
        let storage = SpyCoverStorageProvider()
        let (plugin, _) = await makePlugin(books: [book], storage: storage)
        let bytes = Data([1, 2, 3, 4])

        plugin.setCover(data: bytes, for: book, remoteURL: "https://example.com/cover.jpg", isCustom: true)
        await plugin.lastSave?.value

        let savedEntry = plugin.entry(for: book.id)
        #expect(savedEntry?.title == "Klara y el Sol")
        #expect(savedEntry?.author == "Kazuo Ishiguro")
        #expect(savedEntry?.remoteURL == "https://example.com/cover.jpg")
        #expect(savedEntry?.isCustom == true)
        #expect(plugin.imageData(for: book.id) == bytes)
        #expect(storage.savedImages.count == 1)
        #expect(storage.savedImages.first?.data == bytes)
        #expect(storage.savedEntryLists.last == plugin.entries)
    }

    @Test("Cambiar la portada de un libro sustituye la entrada anterior sin duplicarla")
    func setCoverReplacesPreviousEntry() async {
        let book = Book(title: "Dune", author: "Frank Herbert")
        let storage = SpyCoverStorageProvider()
        let (plugin, _) = await makePlugin(books: [book], storage: storage)

        plugin.setCover(data: Data([1, 2]), for: book, isCustom: false)
        plugin.setCover(data: Data([3, 4, 5]), for: book, isCustom: true)
        await plugin.lastSave?.value

        #expect(plugin.entries.count == 1)
        #expect(plugin.entry(for: book.id)?.isCustom == true)
        #expect(plugin.imageData(for: book.id) == Data([3, 4, 5]))
        #expect(storage.savedEntryLists.last == plugin.entries)
    }

    @Test("Eliminar una portada borra la imagen y actualiza el índice")
    func removeCoverDeletesImageAndEntry() async {
        let book = Book(title: "Dune")
        let storage = SpyCoverStorageProvider()
        let (plugin, _) = await makePlugin(books: [book], storage: storage)
        plugin.setCover(data: Data([9, 8, 7]), for: book, isCustom: true)
        await plugin.lastSave?.value

        plugin.removeCover(for: book.id)
        await plugin.lastSave?.value

        #expect(plugin.entry(for: book.id) == nil)
        #expect(plugin.imageData(for: book.id) == nil)
        #expect(storage.deletedFilenames == ["\(book.id.uuidString).jpg"])
        #expect(storage.savedEntryLists.last?.isEmpty == true)
    }

    @Test("Al borrar un libro, el núcleo avisa y se borra su portada pero no las de otros")
    func deletingBookRemovesItsCover() async {
        let kept = Book(title: "Se queda")
        let removed = Book(title: "Se borra")
        let storage = SpyCoverStorageProvider()
        let (plugin, library) = await makePlugin(books: [kept, removed], storage: storage)
        plugin.setCover(data: Data([1]), for: kept, isCustom: true)
        plugin.setCover(data: Data([2]), for: removed, isCustom: true)
        await plugin.lastSave?.value

        library.removeBook(id: removed.id)
        await plugin.lastSave?.value

        #expect(plugin.entry(for: kept.id) != nil)
        #expect(plugin.imageData(for: kept.id) == Data([1]))
        #expect(plugin.entry(for: removed.id) == nil)
        #expect(plugin.imageData(for: removed.id) == nil)
        #expect(storage.deletedFilenames.contains("\(removed.id.uuidString).jpg"))
        #expect(storage.savedEntryLists.last?.map(\.bookID) == [kept.id])
    }

    @Test("No busca en internet si el título está vacío, es «Libro nuevo» o ya tiene portada personalizada")
    func syncCoverSkipsWithoutNetwork() async {
        let customBook = Book(title: "Dune", author: "Frank Herbert")
        let blankBook = Book(title: "   ")
        let newBook = Book(title: "Libro nuevo")
        let storage = SpyCoverStorageProvider()
        let (plugin, _) = await makePlugin(books: [customBook, blankBook, newBook], storage: storage)
        plugin.setCover(data: Data([42]), for: customBook, isCustom: true)

        await plugin.syncCoverIfNeeded(for: customBook)
        await plugin.syncCoverIfNeeded(for: blankBook)
        await plugin.syncCoverIfNeeded(for: newBook)

        #expect(plugin.imageData(for: customBook.id) == Data([42]))
        #expect(plugin.entry(for: blankBook.id) == nil)
        #expect(plugin.entry(for: newBook.id) == nil)
        #expect(!plugin.isLoading(customBook.id))
        #expect(!plugin.isLoading(blankBook.id))
        #expect(!plugin.isLoading(newBook.id))
    }
}
#endif
