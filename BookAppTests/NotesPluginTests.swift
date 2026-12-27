#if Notas
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de las notas (F2).
final class SpyNoteStorageProvider: NoteStorageProvider {
    var notesToLoad: [BookNote]?
    private(set) var savedLists: [[BookNote]] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(notesToLoad: [BookNote]? = nil) {
        self.notesToLoad = notesToLoad
    }

    func loadNotes() async throws -> [BookNote] {
        guard let notesToLoad else { throw SimulatedError() }
        return notesToLoad
    }

    func saveNotes(_ notes: [BookNote]) async throws {
        savedLists.append(notes)
    }
}

/// F2 Notas y citas: el plugin. Guarda las notas de cada libro y las borra con el libro.
@Suite("Plugin: NotesPlugin (F2)", .serialized)
final class NotesPluginTests {
    static let suiteName = "BookAppTests.NotesPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    func makePlugin(books: [Book] = [], storage: SpyNoteStorageProvider = SpyNoteStorageProvider(),
                    registry: PluginRegistry = PluginRegistry()) async -> (NotesPlugin, BookListViewModel) {
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = NotesPlugin(library: library, storageProvider: storage, defaults: defaults)
        await plugin.loadNotes()
        registry.register(plugin)
        return (plugin, library)
    }

    @Test("Sin fichero, empieza con la cita de ejemplo")
    func startsWithSample() async {
        let (plugin, _) = await makePlugin()

        #expect(plugin.notes == NotesPlugin.sample)
        #expect(plugin.recentQuote?.page == 42)
    }

    @Test("Crear, editar y borrar notas de un libro sin tocar las de otro, y se guarda")
    func updateNotesOnlyThatBook() async {
        let first = UUID()
        let second = UUID()
        let storage = SpyNoteStorageProvider(notesToLoad: [
            BookNote(bookID: first, text: "Vieja"), BookNote(bookID: second, text: "De otro"),
        ])
        let (plugin, _) = await makePlugin(storage: storage)

        plugin.updateNotes([BookNote(bookID: first, kind: .quote, text: "Nueva", page: 7)], for: first)
        await plugin.lastSave?.value

        #expect(plugin.notes(for: first).map(\.text) == ["Nueva"])
        #expect(plugin.notes(for: second).map(\.text) == ["De otro"])
        #expect(storage.savedLists.last == plugin.notes)
    }

    @Test("La cita reciente es la última cita con texto (no una nota)")
    func recentQuote() async {
        var old = BookNote(bookID: UUID(), kind: .quote, text: "Antigua")
        old.createdAt = Date(timeIntervalSinceReferenceDate: 0)
        var recent = BookNote(bookID: UUID(), kind: .quote, text: "Reciente")
        recent.createdAt = Date(timeIntervalSinceReferenceDate: 1_000)
        var note = BookNote(bookID: UUID(), kind: .note, text: "Una nota")
        note.createdAt = Date(timeIntervalSinceReferenceDate: 2_000)
        let (plugin, _) = await makePlugin(storage: SpyNoteStorageProvider(notesToLoad: [old, recent, note]))

        #expect(plugin.recentQuote?.text == "Reciente")
    }

    @Test("Al borrar un libro, el núcleo avisa y el plugin borra sus notas")
    func deletingABookRemovesItsNotes() async {
        let book = Book(title: "Se borra")
        let registry = PluginRegistry()
        let (plugin, library) = await makePlugin(
            books: [book],
            storage: SpyNoteStorageProvider(notesToLoad: [BookNote(bookID: book.id, text: "Nota")]),
            registry: registry
        )

        library.removeBook(id: book.id)

        #expect(plugin.notes.isEmpty)
    }

    @Test("El ajuste «Mostrar notas y citas» apaga sus vistas y sus metas, y se conserva")
    func setting() async {
        let (plugin, _) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.milestones.map(\.current) == [1, 1])

        plugin.showNotes = false

        #expect(!plugin.isEnabled)
        #expect(plugin.milestones.isEmpty)
        #expect(defaults.object(forKey: "showNotes") as? Bool == false)
    }
}
#endif
