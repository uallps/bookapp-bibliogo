#if Estadisticas
import Foundation
import Testing
@testable import BookApp

/// F5 Estadísticas: el modelo. Lógica pura.
@Suite("Estadísticas: BookStatistics")
struct BookStatisticsTests {

    @Test("Cuenta los libros por estado y el porcentaje terminado")
    func statistics() {
        let books = [
            Book(title: "A"),
            Book(title: "B", status: .leyendo),
            Book(title: "C", status: .terminado),
            Book(title: "D", status: .terminado),
        ]

        let statistics = BookStatistics(books: books)

        #expect(statistics.totalBooks == 4)
        #expect(statistics.count(for: .pendiente) == 1)
        #expect(statistics.count(for: .leyendo) == 1)
        #expect(statistics.count(for: .terminado) == 2)
        #expect(statistics.completionPercentage == 50)
    }

    @Test("Sin libros, los porcentajes son 0 (no se divide entre 0)")
    func statisticsWithoutBooks() {
        let statistics = BookStatistics(books: [])

        #expect(statistics.totalBooks == 0)
        #expect(statistics.percentage(for: .leyendo) == 0)
    }
}

/// F5 Estadísticas: el plugin. No guarda datos: calcula las cifras de la biblioteca.
@Suite("Plugin: StatisticsPlugin (F5)", .serialized)
final class StatisticsPluginTests {
    static let suiteName = "BookAppTests.StatisticsPlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    @Test("Las cifras cambian al cambiar un estado")
    func followsTheLibrary() async {
        let book = Book(title: "Dune")
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: [book, Book(title: "Otro")]))
        let plugin = StatisticsPlugin(library: library, defaults: defaults)
        #expect(plugin.statistics.count(for: .pendiente) == 2)

        library.advanceStatus(id: book.id)

        #expect(plugin.statistics.count(for: .pendiente) == 1)
        #expect(plugin.statistics.count(for: .leyendo) == 1)
        #expect(plugin.statistics.totalBooks == 2)
    }

    @Test("Tiene su pantalla en la barra lateral mientras su ajuste está encendido")
    func screenAndSetting() async {
        let library = await makeViewModel()
        let plugin = StatisticsPlugin(library: library, defaults: defaults)
        let registry = PluginRegistry()
        registry.register(plugin)
        #expect(registry.screens().count == 1)

        plugin.showStatistics = false

        #expect(registry.screens().isEmpty)
        #expect(defaults.object(forKey: "showStatistics") as? Bool == false)
    }
}
#endif
