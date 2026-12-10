#if Sugerencia
import SwiftUI
import Observation

/// Plugin de O1 Sugerencia de próxima lectura (trait `Sugerencia`).
/// - Como plugin de datos, limpia la sugerencia actual si el libro se borra o cambia de estado.
/// - Como plugin de vista, aporta su pantalla propia en la barra lateral y su ajuste en Ajustes.
@Observable
final class SuggestionPlugin: DataPlugin, ViewPlugin {
    let name = "Sugerencia de próxima lectura"

    /// Criterios de la estrategia por tiempo y extensión. Es estado de la pantalla: no se guarda.
    var criteria = SuggestionCriteria()
    private(set) var currentSuggestion: BookSuggestion?

    /// El ajuste «Mostrar sugerencias de lectura». Es del plugin, no de AppConfig:
    /// así el plugin se añade sin tocar el núcleo.
    var showSuggestions: Bool {
        didSet {
            defaults.set(showSuggestions, forKey: Self.showSuggestionsKey)
            // En Linux y Windows, UserDefaults escribe en disco más tarde: lo forzamos ya.
            defaults.synchronize()
        }
    }

    @ObservationIgnored private let library: BookListViewModel
    @ObservationIgnored private let strategy: SuggestionStrategy
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let registry: PluginRegistry

    private static let showSuggestionsKey = "showReadingSuggestions"

    init(
        library: BookListViewModel,
        strategy: SuggestionStrategy = ActiveSuggestionStrategy.current,
        defaults: UserDefaults = .standard,
        registry: PluginRegistry = .shared
    ) {
        self.library = library
        self.strategy = strategy
        self.defaults = defaults
        self.registry = registry
        showSuggestions = defaults.object(forKey: Self.showSuggestionsKey) as? Bool ?? true
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init(library: context.library, registry: context.registry)
    }

    var strategyName: String { strategy.strategyName }
    var strategyDescription: String { strategy.strategyDescription }
    var usesTimeAndLength: Bool { ActiveSuggestionStrategy.isTimeAndLength }

    /// Sugerencia visible en pantalla: devuelve únicamente `currentSuggestion` mientras
    /// el libro siga pendiente (nunca recalcula durante el redibujado).
    var displayedSuggestion: BookSuggestion? {
        guard let current = currentSuggestion,
              library.books.contains(where: { $0.id == current.book.id && $0.status == .pendiente }) else {
            return nil
        }
        return current
    }

    /// Calcula la sugerencia al entrar en la pantalla.
    /// Si O8 Cola de lectura está en el producto y tiene algún libro pendiente, propone
    /// siempre el primero de la cola; si no, mantiene la sugerencia actual o usa la estrategia XOR.
    func ensureSuggestion() {
        if let queued = firstQueuedBookSuggestion() {
            currentSuggestion = queued
            return
        }
        if displayedSuggestion == nil {
            suggestNext(avoidCurrent: false, preferQueue: false)
        }
    }

    /// Genera una nueva sugerencia.
    /// - Parameters:
    ///   - avoidCurrent: evita repetir el libro actual cuando hay más de un pendiente.
    ///   - preferQueue: si es `true` y O8 Cola de lectura tiene libros, propone el primero de la cola.
    func suggestNext(avoidCurrent: Bool = true, preferQueue: Bool = false) {
        if preferQueue, let queued = firstQueuedBookSuggestion() {
            currentSuggestion = queued
            return
        }
        let excludedID = avoidCurrent ? currentSuggestion?.book.id : nil
        currentSuggestion = strategy.suggest(
            from: library.books,
            progress: library.progress,
            criteria: criteria,
            excluding: excludedID
        )
    }

    /// Marca el libro sugerido como «Leyendo» y actualiza la sugerencia.
    func startReading(_ book: Book) {
        library.advanceStatus(id: book.id)
        suggestNext(avoidCurrent: false, preferQueue: true)
    }

    /// Interacción con O8 Cola de lectura: cuando ambos traits están en el mismo producto
    /// y la cola está activa y no vacía, propone su primer libro pendiente.
    private func firstQueuedBookSuggestion() -> BookSuggestion? {
#if ColaLectura
        guard let queuePlugin = registry.plugin(ReadingQueuePlugin.self),
              queuePlugin.isEnabled,
              let nextBook = queuePlugin.nextBook(in: library.books),
              nextBook.status == .pendiente else {
            return nil
        }
        let pages = library.progress.first(where: { $0.bookID == nextBook.id && $0.totalPages > 0 })?.totalPages
        let estimate = pages.map { RandomSuggestionStrategy.formatReadingTime(pages: $0) }
        return BookSuggestion(
            book: nextBook,
            totalPages: pages,
            reason: "Es el primer libro de tu cola de lectura.",
            estimatedReadingTime: estimate
        )
#else
        return nil
#endif
    }

    // MARK: - DataPlugin: el registro nos avisa de lo que pasa con los libros

    func didChangeStatus(of book: Book, from oldStatus: ReadingStatus) {
        if currentSuggestion?.book.id == book.id, book.status != .pendiente {
            currentSuggestion = nil
        }
    }

    func didDeleteBook(id: UUID) {
        if currentSuggestion?.book.id == id {
            currentSuggestion = nil
        }
    }

    // MARK: - ViewPlugin: las vistas que el plugin aporta

    var isEnabled: Bool { showSuggestions }

    /// Las sugerencias no añaden vistas en la fila, el detalle ni encima de la biblioteca.
    func bookRowView(for book: Book) -> EmptyView { EmptyView() }
    func bookDetailView(for book: Book) -> EmptyView { EmptyView() }
    func libraryView() -> EmptyView { EmptyView() }

    var screenTitle: String? { "Sugerencia" }
    var screenSystemImage: String { "sparkles" }

    func screenView() -> NextReadingSuggestionView {
        NextReadingSuggestionView(plugin: self)
    }

    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar sugerencias de lectura",
            subtitle: "Propone tu próxima lectura pendiente (\(strategyName.lowercased()))",
            systemImage: "sparkles",
            isOn: Binding(
                get: { self.showSuggestions },
                set: { self.showSuggestions = $0 }
            )
        )
    }
}
#endif
