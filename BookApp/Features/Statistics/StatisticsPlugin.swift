#if Estadisticas
import SwiftUI
import Observation

/// Plugin de F5 Estadísticas. No guarda datos: calcula el total de libros y cuántos hay en
/// cada estado a partir de la biblioteca. Como plugin de vista, aporta su pantalla en la
/// barra lateral y su ajuste.
@Observable
final class StatisticsPlugin: ViewPlugin {
    let name = "Estadísticas"

    /// El ajuste «Mostrar estadísticas». Se guarda en UserDefaults.
    var showStatistics: Bool {
        didSet {
            defaults.set(showStatistics, forKey: Self.showStatisticsKey)
            defaults.synchronize()
        }
    }

    @ObservationIgnored private let library: BookListViewModel
    @ObservationIgnored private let defaults: UserDefaults

    private static let showStatisticsKey = "showStatistics"

    init(library: BookListViewModel, defaults: UserDefaults = .standard) {
        self.library = library
        self.defaults = defaults
        showStatistics = defaults.object(forKey: Self.showStatisticsKey) as? Bool ?? true
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init(library: context.library)
    }

    /// Las cifras de la biblioteca ahora mismo: cambian al cambiar un estado.
    var statistics: BookStatistics {
        BookStatistics(books: library.books)
    }

    // MARK: - ViewPlugin: las vistas que el plugin aporta

    var isEnabled: Bool { showStatistics }

    func bookRowView(for book: Book) -> EmptyView { EmptyView() }

    func bookDetailView(for book: Book) -> EmptyView { EmptyView() }

    /// En Ajustes, «Mostrar estadísticas».
    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar estadísticas",
            subtitle: "Total de libros y cuántos hay en cada estado",
            systemImage: "checklist",
            isOn: Binding(
                get: { self.showStatistics },
                set: { self.showStatistics = $0 }
            )
        )
    }

    func libraryView() -> EmptyView { EmptyView() }

    /// Su pantalla en la barra lateral: «Hábitos» en Apple y «Estadísticas» en Linux y Windows.
    var screenTitle: String? {
#if !canImport(SwiftOpenUI)
        "Hábitos"
#else
        "Estadísticas"
#endif
    }

    var screenSystemImage: String {
#if !canImport(SwiftOpenUI)
        "leaf.fill"
#else
        "checklist"
#endif
    }

    /// La pantalla lee la biblioteca en su propio body: las cifras están siempre al día.
    func screenView() -> some View {
        StatisticsScreen(plugin: self)
    }
}

/// La pantalla de estadísticas, con las cifras calculadas cada vez que se dibuja.
private struct StatisticsScreen: View {
    let plugin: StatisticsPlugin

    var body: some View {
        StatisticsView(statistics: plugin.statistics)
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension StatisticsPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        let stats = statistics
        let statuses = [stats.pendingCount, stats.readingCount, stats.completedCount].filter { $0 > 0 }.count
        return [
            Milestone(id: "f5_balanced_reader", title: "Equilibrio lector",
                      description: "Ten libros pendientes, en lectura y terminados al mismo tiempo.",
                      systemImage: "chart.pie.fill", target: 3, current: statuses),
        ]
    }
}
#endif
