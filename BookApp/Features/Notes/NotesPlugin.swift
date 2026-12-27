#if Notas
import SwiftUI
import Observation

/// Plugin de F2 Notas y citas. Guarda las notas de cada libro en su propio fichero; como
/// plugin de datos, borra las de un libro cuando se borra el libro; como plugin de vista,
/// aporta la sección del detalle, la cita más reciente encima de la biblioteca y su ajuste.
@Observable
final class NotesPlugin: DataPlugin, ViewPlugin {
    let name = "Notas y citas"

    /// Todas las notas, enlazadas por bookID. Cada cambio se guarda.
    private(set) var notes: [BookNote] = NotesPlugin.sample {
        didSet { save() }
    }

    /// El ajuste «Mostrar notas y citas». Se guarda en UserDefaults.
    var showNotes: Bool {
        didSet {
            defaults.set(showNotes, forKey: Self.showNotesKey)
            defaults.synchronize()
        }
    }

    /// Una cita de ejemplo, en un libro de ejemplo del Core.
    static let sample = [
        BookNote(bookID: BookListViewModel.junco.id, kind: .quote,
                 text: "La memoria de las palabras impresas nos rescata del olvido cotidiano.", page: 42)
    ]

    @ObservationIgnored private let library: BookListViewModel
    @ObservationIgnored private let storageProvider: NoteStorageProvider
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    private static let showNotesKey = "showNotes"

    init(library: BookListViewModel,
         storageProvider: NoteStorageProvider = JSONNoteStorageProvider(),
         defaults: UserDefaults = .standard) {
        self.library = library
        self.storageProvider = storageProvider
        self.defaults = defaults
        showNotes = defaults.object(forKey: Self.showNotesKey) as? Bool ?? true
        Task { await loadNotes() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init(library: context.library)
    }

    /// Carga las notas guardadas, solo la primera vez. Si aún no hay fichero, las de ejemplo.
    func loadNotes() async {
        guard !loaded else { return }
        loaded = true
        do {
            notes = try await storageProvider.loadNotes()
        } catch {
            print("No se han cargado las notas: \(error)")
        }
    }

    /// Las notas del libro con ese id.
    func notes(for bookID: UUID) -> [BookNote] {
        notes.filter { $0.bookID == bookID }
    }

    /// Reemplaza todas las notas de un libro de golpe (lo usa el detalle vía Binding).
    func updateNotes(_ newNotes: [BookNote], for bookID: UUID) {
        var updated = notes.filter { $0.bookID != bookID }
        updated.append(contentsOf: newNotes)
        notes = updated // un solo cambio: se guarda una vez
    }

    /// La cita más reciente con texto, para la tarjeta de la biblioteca.
    var recentQuote: BookNote? {
        notes
            .filter { $0.kind == .quote && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .max { $0.createdAt <= $1.createdAt }
    }

    // MARK: - DataPlugin: el registro nos avisa al borrar un libro

    func willDeleteBook(_ book: Book) {
        guard !notes(for: book.id).isEmpty else { return }
        updateNotes([], for: book.id)
        print("\(name): borradas las notas de «\(book.title)»")
    }

    // MARK: - ViewPlugin: las vistas que el plugin aporta

    var isEnabled: Bool { showNotes }

    func bookRowView(for book: Book) -> EmptyView { EmptyView() }

    /// En el detalle, la sección para crear, editar y borrar notas y citas.
    func bookDetailView(for book: Book) -> some View {
        NotesSection(
            notes: Binding(
                get: { self.notes(for: book.id) },
                set: { self.updateNotes($0, for: book.id) }
            ),
            bookID: book.id
        )
    }

    /// En Ajustes, «Mostrar notas y citas».
    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar notas y citas",
            subtitle: "Apuntar notas y citas en cada libro",
            systemImage: "quote.opening",
            isOn: Binding(
                get: { self.showNotes },
                set: { self.showNotes = $0 }
            )
        )
    }

    /// Encima de la biblioteca, la cita guardada más reciente (si hay alguna).
    @ViewBuilder
    func libraryView() -> some View {
        if let quote = recentQuote {
            RecentQuoteCard(quote: quote, bookTitle: library.book(id: quote.bookID)?.title)
        }
    }

    /// Las notas no tienen pantalla propia.
    func screenView() -> EmptyView { EmptyView() }

    private func save() {
        let notes = notes
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveNotes(notes)
            } catch {
                print("No se han guardado las notas: \(error)")
            }
        }
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension NotesPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        let quotes = notes.filter { $0.kind == .quote }.count
        return [
            Milestone(id: "f2_first_note", title: "Primer apunte",
                      description: "Guarda tu primera nota o cita literaria.",
                      systemImage: "note.text", target: 1, current: notes.count),
            Milestone(id: "f2_three_quotes", title: "Cazador de citas",
                      description: "Colecciona 3 citas de tus libros.",
                      systemImage: "quote.opening", target: 3, current: quotes),
        ]
    }
}
#endif
