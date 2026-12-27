#if Valoraciones
import SwiftUI
import Observation

/// Plugin de F4 Valoraciones y reseñas. Guarda las valoraciones de cada libro en su propio
/// fichero; como plugin de datos, borra las de un libro cuando se borra el libro; como
/// plugin de vista, aporta las estrellas de la fila, la sección del detalle y su ajuste.
/// Ofrece la valoración media a las demás características (`RatingProvider`).
@Observable
final class RatingsPlugin: DataPlugin, ViewPlugin, RatingProvider {
    let name = "Valoraciones"

    /// Todas las valoraciones, enlazadas por bookID. Cada cambio se guarda.
    private(set) var reviews: [BookReview] = RatingsPlugin.sample {
        didSet { save() }
    }

    /// El ajuste «Mostrar valoraciones». Se guarda en UserDefaults.
    var showRatings: Bool {
        didSet {
            defaults.set(showRatings, forKey: Self.showRatingsKey)
            defaults.synchronize()
        }
    }

    /// Valoraciones de ejemplo (de otros lectores), en los libros de ejemplo del Core.
    static let sample = [
        BookReview(bookID: BookListViewModel.dune.id, userName: "Elena Vega", rating: 5,
                   comment: "Una obra maestra de la ciencia ficción. El universo es increíblemente detallado."),
        BookReview(bookID: BookListViewModel.dune.id, userName: "Marcos S.", rating: 4,
                   comment: "Gran historia y personajes, aunque a veces el ritmo es algo lento."),
        BookReview(bookID: BookListViewModel.junco.id, userName: "Laura Gómez", rating: 5,
                   comment: "Fascinante recorrido por la historia de los libros en la antigüedad."),
        BookReview(bookID: BookListViewModel.klara.id, userName: "David R.", rating: 4,
                   comment: "Una historia conmovedora sobre la inteligencia artificial y el amor."),
    ]

    @ObservationIgnored private let storageProvider: ReviewStorageProvider
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    private static let showRatingsKey = "showRatings"

    init(storageProvider: ReviewStorageProvider = JSONReviewStorageProvider(),
         defaults: UserDefaults = .standard) {
        self.storageProvider = storageProvider
        self.defaults = defaults
        showRatings = defaults.object(forKey: Self.showRatingsKey) as? Bool ?? true
        Task { await loadReviews() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init()
    }

    /// Carga las valoraciones guardadas, solo la primera vez. Si aún no hay fichero, las de ejemplo.
    func loadReviews() async {
        guard !loaded else { return }
        loaded = true
        do {
            reviews = try await storageProvider.loadReviews()
        } catch {
            print("No se han cargado las valoraciones: \(error)")
        }
    }

    /// Las valoraciones del libro con ese id.
    func reviews(for bookID: UUID) -> [BookReview] {
        reviews.filter { $0.bookID == bookID }
    }

    /// Reemplaza todas las valoraciones de un libro de golpe (lo usa el detalle vía Binding).
    func updateReviews(_ newReviews: [BookReview], for bookID: UUID) {
        var updated = reviews.filter { $0.bookID != bookID }
        updated.append(contentsOf: newReviews)
        reviews = updated // un solo cambio: se guarda una vez
    }

    // MARK: - RatingProvider: la media, para las demás características

    /// Valoración media del libro (1.0 - 5.0), o nil si no tiene valoraciones.
    func averageRating(for bookID: UUID) -> Double? {
        let bookReviews = reviews(for: bookID)
        guard !bookReviews.isEmpty else { return nil }
        let total = bookReviews.reduce(0) { $0 + $1.rating }
        return Double(total) / Double(bookReviews.count)
    }

    func addRating(_ stars: Int, comment: String, for bookID: UUID) {
        var bookReviews = reviews(for: bookID)
        bookReviews.append(BookReview(bookID: bookID, userName: "Tú", rating: stars,
                                      comment: comment, isUserReview: true))
        updateReviews(bookReviews, for: bookID)
    }

    // MARK: - DataPlugin: el registro nos avisa al borrar un libro

    func willDeleteBook(_ book: Book) {
        guard !reviews(for: book.id).isEmpty else { return }
        updateReviews([], for: book.id)
        print("\(name): borradas las valoraciones de «\(book.title)»")
    }

    // MARK: - ViewPlugin: las vistas que el plugin aporta

    var isEnabled: Bool { showRatings }

    /// En la fila, la media y el número de valoraciones (si tiene alguna).
    @ViewBuilder
    func bookRowView(for book: Book) -> some View {
        if let average = averageRating(for: book.id) {
            RatingBadge(average: average, count: reviews(for: book.id).count)
        }
    }

    /// En el detalle, las valoraciones del libro y el formulario para añadir la propia.
    func bookDetailView(for book: Book) -> some View {
        RatingsSection(
            reviews: Binding(
                get: { self.reviews(for: book.id) },
                set: { self.updateReviews($0, for: book.id) }
            ),
            bookID: book.id
        )
    }

    /// En Ajustes, «Mostrar valoraciones».
    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar valoraciones",
            subtitle: "Ver estrellas y nota media en cada libro",
            systemImage: "star.fill",
            isOn: Binding(
                get: { self.showRatings },
                set: { self.showRatings = $0 }
            )
        )
    }

    func libraryView() -> EmptyView { EmptyView() }

    /// Las valoraciones no tienen pantalla propia.
    func screenView() -> EmptyView { EmptyView() }

    private func save() {
        let reviews = reviews
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveReviews(reviews)
            } catch {
                print("No se han guardado las valoraciones: \(error)")
            }
        }
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension RatingsPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        let ownReviews = reviews.filter(\.isUserReview)
        let fiveStars = ownReviews.filter { $0.rating == 5 }.count
        return [
            Milestone(id: "f4_first_review", title: "Crítico literario",
                      description: "Escribe tu primera valoración personal.",
                      systemImage: "star.bubble.fill", target: 1, current: ownReviews.count),
            Milestone(id: "f4_five_star", title: "Obra maestra",
                      description: "Otorga 5 estrellas a un libro en tu valoración.",
                      systemImage: "star.fill", target: 1, current: fiveStars),
        ]
    }
}
#endif
