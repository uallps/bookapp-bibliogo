#if Valoraciones
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de las valoraciones (F4).
final class SpyReviewStorageProvider: ReviewStorageProvider {
    var reviewsToLoad: [BookReview]?
    private(set) var savedLists: [[BookReview]] = []

    /// Sin datos que cargar, la carga falla como si aún no hubiera fichero.
    init(reviewsToLoad: [BookReview]? = nil) {
        self.reviewsToLoad = reviewsToLoad
    }

    func loadReviews() async throws -> [BookReview] {
        guard let reviewsToLoad else { throw SimulatedError() }
        return reviewsToLoad
    }

    func saveReviews(_ reviews: [BookReview]) async throws {
        savedLists.append(reviews)
    }
}

/// F4 Valoraciones: el modelo. Lógica pura.
@Suite("Valoraciones: BookReview")
struct BookReviewTests {

    @Test("La valoración siempre queda entre 1 y 5 estrellas", arguments: [
        (0, 1), (1, 1), (3, 3), (5, 5), (9, 5),
    ])
    func ratingIsClamped(rating: Int, expected: Int) {
        let review = BookReview(bookID: UUID(), userName: "Tú", rating: rating)

        #expect(review.rating == expected)
    }
}

/// F4 Valoraciones: el plugin. Guarda las valoraciones, calcula la media y la ofrece a
/// otras características (`RatingProvider`).
@Suite("Plugin: RatingsPlugin (F4)", .serialized)
final class RatingsPluginTests {
    static let suiteName = "BookAppTests.RatingsPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    func makePlugin(storage: SpyReviewStorageProvider = SpyReviewStorageProvider()) async -> RatingsPlugin {
        let plugin = RatingsPlugin(storageProvider: storage, defaults: defaults)
        await plugin.loadReviews()
        return plugin
    }

    @Test("Sin fichero, empieza con las valoraciones de ejemplo")
    func startsWithSample() async {
        let plugin = await makePlugin()

        #expect(plugin.reviews == RatingsPlugin.sample)
        #expect(plugin.averageRating(for: BookListViewModel.dune.id) == 4.5)
    }

    @Test("Valoración media de un libro; sin valoraciones, ninguna")
    func averageRating() async {
        let plugin = await makePlugin(storage: SpyReviewStorageProvider(reviewsToLoad: []))
        let bookID = UUID()

        #expect(plugin.averageRating(for: bookID) == nil)

        plugin.updateReviews([
            BookReview(bookID: bookID, userName: "Ana", rating: 5),
            BookReview(bookID: bookID, userName: "Luis", rating: 4),
        ], for: bookID)

        #expect(plugin.averageRating(for: bookID) == 4.5)
    }

    @Test("Modificar las valoraciones de un libro no toca las de otro, y se guarda")
    func updateOnlyThatBook() async {
        let first = UUID()
        let second = UUID()
        let storage = SpyReviewStorageProvider(reviewsToLoad: [
            BookReview(bookID: first, userName: "Tú", rating: 2), BookReview(bookID: second, userName: "Ana", rating: 3),
        ])
        let plugin = await makePlugin(storage: storage)

        plugin.updateReviews([BookReview(bookID: first, userName: "Tú", rating: 5, comment: "Mejor")], for: first)
        await plugin.lastSave?.value

        #expect(plugin.reviews(for: first).map(\.rating) == [5])
        #expect(plugin.reviews(for: second).map(\.rating) == [3])
        #expect(storage.savedLists.last == plugin.reviews)
    }

    @Test("Modificar una valoración propia cambia sus estrellas y su reseña, conserva id y fecha, y se guarda")
    func editOwnReview() async {
        let bookID = UUID()
        let mine = BookReview(bookID: bookID, userName: "Tú", rating: 3, comment: "Regular",
                              date: Date(timeIntervalSinceReferenceDate: 0), isUserReview: true)
        let other = BookReview(bookID: bookID, userName: "Ana", rating: 4)
        let storage = SpyReviewStorageProvider(reviewsToLoad: [mine, other])
        let plugin = await makePlugin(storage: storage)

        // Lo que hace la sección del detalle a través de su Binding.
        var reviews = plugin.reviews(for: bookID)
        reviews.edit(id: mine.id, userName: "Tú", rating: 5, comment: "Mejor a la segunda")
        plugin.updateReviews(reviews, for: bookID)
        await plugin.lastSave?.value

        let edited = BookReview(id: mine.id, bookID: bookID, userName: "Tú", rating: 5,
                                comment: "Mejor a la segunda", date: mine.date, isUserReview: true)
        #expect(plugin.reviews(for: bookID) == [edited, other])
        #expect(plugin.averageRating(for: bookID) == 4.5)
        #expect(storage.savedLists.last == plugin.reviews)
    }

    @Test("Al modificar, la puntuación sigue entre 1 y 5, y las valoraciones de otros lectores no cambian")
    func editLimits() {
        let mine = BookReview(bookID: UUID(), userName: "Tú", rating: 3, isUserReview: true)
        let other = BookReview(bookID: UUID(), userName: "Ana", rating: 4)
        var reviews = [mine, other]

        reviews.edit(id: mine.id, userName: "Tú", rating: 9, comment: "")
        reviews.edit(id: other.id, userName: "Ana", rating: 1, comment: "")
        reviews.edit(id: UUID(), userName: "Nadie", rating: 1, comment: "")

        #expect(reviews.map(\.rating) == [5, 4])
    }

    @Test("Ofrece la media y añade valoraciones propias para otras características")
    func ratingProvider() async {
        let plugin = await makePlugin(storage: SpyReviewStorageProvider(reviewsToLoad: []))
        let provider: any RatingProvider = plugin
        let bookID = UUID()

        provider.addRating(4, comment: "Importada", for: bookID)

        #expect(provider.averageRating(for: bookID) == 4)
        #expect(plugin.reviews(for: bookID).first?.isUserReview == true)
        #expect(plugin.reviews(for: bookID).first?.userName == "Tú")
    }

    @Test("Al borrar un libro, el núcleo avisa y el plugin borra sus valoraciones")
    func deletingABookRemovesItsReviews() async {
        let book = Book(title: "Se borra")
        let plugin = await makePlugin(storage: SpyReviewStorageProvider(reviewsToLoad: [
            BookReview(bookID: book.id, userName: "Tú", rating: 3),
        ]))
        let registry = PluginRegistry()
        registry.register(plugin)
        let viewModel = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book]), registry: registry)

        viewModel.removeBook(id: book.id)

        #expect(plugin.reviews.isEmpty)
    }

    @Test("El ajuste «Mostrar valoraciones» apaga sus vistas y sus metas, y se conserva")
    func setting() async {
        let plugin = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.milestones.map(\.id) == ["f4_first_review", "f4_five_star"])

        plugin.showRatings = false

        #expect(!plugin.isEnabled)
        #expect(plugin.milestones.isEmpty)
        #expect(await makePlugin().showRatings == false)
    }
}
#endif
