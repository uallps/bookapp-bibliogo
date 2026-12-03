import Foundation

/// Registro de plugins. El núcleo habla con el registro, nunca con un plugin concreto.
final class PluginRegistry {
    /// Un único registro para toda la app (patrón Singleton).
    static let shared = PluginRegistry()

    /// Los plugins registrados, en el orden en que se registraron.
    private(set) var plugins: [FeaturePlugin] = []

    private init() {}

    /// Añade un plugin. Registrar dos veces el mismo no hace nada.
    func register(_ plugin: FeaturePlugin) {
        guard !plugins.contains(where: { $0 === plugin }) else { return }
        plugins.append(plugin)
        print("Plugin registrado: \(plugin.name)")
    }

    /// Devuelve el primer plugin registrado de un tipo concreto.
    func plugin<T>(ofType type: T.Type) -> T? {
        plugins.compactMap { $0 as? T }.first
    }

    /// Los plugins que quieren saber qué pasa con los libros.
    private var dataPlugins: [DataPlugin] {
        plugins.compactMap { $0 as? DataPlugin }
    }

    /// Plugins que aportan una pantalla principal en la navegación.
    var navigationPlugins: [NavigationPlugin] {
        plugins.compactMap { $0 as? NavigationPlugin }
    }

    /// Plugins que aportan una sección al detalle del libro.
    var detailPlugins: [BookDetailPlugin] {
        plugins.compactMap { $0 as? BookDetailPlugin }
    }

    /// Plugins que aportan una etiqueta a cada fila de la biblioteca.
    var rowPlugins: [BookRowPlugin] {
        plugins.compactMap { $0 as? BookRowPlugin }
    }

    /// Avisa a los plugins de datos de que un libro se va a borrar.
    func notifyBookWillBeDeleted(_ book: Book) {
        for plugin in dataPlugins {
            plugin.willDeleteBook(book)
        }
    }

    /// Avisa a los plugins de datos de que un libro se ha borrado.
    func notifyBookDidDelete(id: UUID) {
        for plugin in dataPlugins {
            plugin.didDeleteBook(id: id)
        }
    }

    /// Avisa a los plugins de datos de que un libro ha cambiado de estado.
    func notifyStatusChanged(of book: Book, from oldStatus: ReadingStatus) {
        for plugin in dataPlugins {
            plugin.didChangeStatus(of: book, from: oldStatus)
        }
    }
}
