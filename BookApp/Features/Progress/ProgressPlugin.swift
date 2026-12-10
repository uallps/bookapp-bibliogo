#if Progreso
import SwiftUI
import Observation

/// Plugin de F1 Progreso. Guarda el total de páginas y la página actual de cada libro en
/// su propio fichero; como plugin de datos, borra el progreso de un libro cuando se borra
/// el libro; como plugin de vista, aporta la barra de la fila, la sección del detalle y su
/// ajuste. Ofrece las páginas a las demás características (`PageProvider`).
@Observable
final class ProgressPlugin: DataPlugin, ViewPlugin, PageProvider {
    let name = "Progreso"

    /// Un registro por libro, enlazado por bookID. Cada cambio se guarda.
    private(set) var progress: [ReadingProgress] = ProgressPlugin.sample {
        didSet { save() }
    }

    /// El ajuste «Mostrar progreso de lectura». Se guarda en UserDefaults.
    var showProgress: Bool {
        didSet {
            defaults.set(showProgress, forKey: Self.showProgressKey)
            defaults.synchronize()
        }
    }

    /// Progreso de ejemplo: va con los libros de ejemplo del Core (mismos ids).
    static let sample = [
        ReadingProgress(bookID: BookListViewModel.junco.id, totalPages: 456, currentPage: 120)
    ]

    @ObservationIgnored private let storageProvider: ProgressStorageProvider
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    private static let showProgressKey = "showProgress"

    init(storageProvider: ProgressStorageProvider = JSONProgressStorageProvider(),
         defaults: UserDefaults = .standard) {
        self.storageProvider = storageProvider
        self.defaults = defaults
        showProgress = defaults.object(forKey: Self.showProgressKey) as? Bool ?? true
        Task { await loadProgress() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init()
    }

    /// Carga el progreso guardado, solo la primera vez. Si aún no hay fichero, el de ejemplo.
    func loadProgress() async {
        guard !loaded else { return }
        loaded = true
        do {
            progress = try await storageProvider.loadProgress()
        } catch {
            print("No se ha cargado el progreso: \(error)")
        }
    }

    /// El progreso de un libro, si ya tiene.
    func progress(for bookID: UUID) -> ReadingProgress? {
        progress.first { $0.bookID == bookID }
    }

    /// Sustituye el progreso de ese libro, o lo añade si aún no tenía.
    func updateProgress(_ newProgress: ReadingProgress) {
        if let index = progress.firstIndex(where: { $0.bookID == newProgress.bookID }) {
            progress[index] = newProgress
        } else {
            progress.append(newProgress)
        }
    }

    // MARK: - PageProvider: las páginas, para las demás características

    func pages(for bookID: UUID) -> (current: Int, total: Int)? {
        guard let progress = progress(for: bookID), progress.totalPages > 0 else { return nil }
        return (progress.currentPage, progress.totalPages)
    }

    func setPages(current: Int, total: Int, for bookID: UUID) {
        updateProgress(ReadingProgress(bookID: bookID, totalPages: total, currentPage: current))
    }

    // MARK: - DataPlugin: el registro nos avisa al borrar un libro

    func willDeleteBook(_ book: Book) {
        guard progress(for: book.id) != nil else { return }
        progress.removeAll { $0.bookID == book.id }
        print("\(name): borrado el progreso de «\(book.title)»")
    }

    // MARK: - ViewPlugin: las vistas que el plugin aporta

    var isEnabled: Bool { showProgress }

    /// En la fila, la barra y las páginas (solo con un total de páginas válido).
    @ViewBuilder
    func bookRowView(for book: Book) -> some View {
        if let progress = progress(for: book.id), progress.totalPages > 0 {
            ProgressRowView(progress: progress)
        }
    }

    /// En el detalle, la sección para indicar el total de páginas y la página actual.
    /// Si el libro aún no tiene progreso, empieza en 0 páginas.
    func bookDetailView(for book: Book) -> some View {
        ProgressSection(progress: Binding(
            get: { self.progress(for: book.id) ?? ReadingProgress(bookID: book.id, totalPages: 0, currentPage: 0) },
            set: { self.updateProgress($0) }
        ))
    }

    /// En Ajustes, «Mostrar progreso de lectura».
    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar progreso de lectura",
            subtitle: "Mostrar barra de avance y páginas leídas",
            systemImage: "book.pages",
            isOn: Binding(
                get: { self.showProgress },
                set: { self.showProgress = $0 }
            )
        )
    }

    func libraryView() -> EmptyView { EmptyView() }

    /// El progreso no tiene pantalla propia.
    func screenView() -> EmptyView { EmptyView() }

    private func save() {
        let progress = progress
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveProgress(progress)
            } catch {
                print("No se ha guardado el progreso: \(error)")
            }
        }
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension ProgressPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        let started = progress.filter { $0.currentPage > 0 }.count
        let pagesRead = progress.reduce(0) { $0 + max(0, $1.currentPage) }
        return [
            Milestone(id: "f1_first_progress", title: "Marcapáginas",
                      description: "Registra tu avance en al menos un libro.",
                      systemImage: "bookmark.fill", target: 1, current: started),
            Milestone(id: "f1_500_pages", title: "Maratón de páginas",
                      description: "Acumula 500 páginas leídas entre tus lecturas.",
                      systemImage: "book.pages.fill", target: 500, current: pagesRead),
        ]
    }
}
#endif
