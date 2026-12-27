import SwiftUI

/// Registro de plugins. El núcleo habla con el registro, nunca con un plugin concreto.
final class PluginRegistry {
    /// Un único registro para toda la app (patrón Singleton).
    static let shared = PluginRegistry()

    /// Los plugins registrados, en el orden en que se registraron.
    private(set) var plugins: [FeaturePlugin] = []

    /// No es privado: cada prueba puede crear su propio registro vacío y no compartir
    /// los plugins con las demás pruebas ni con la app.
    init() {}

    /// Añade un plugin ya creado. Registrar dos veces el mismo no hace nada.
    func register(_ plugin: FeaturePlugin) {
        guard !plugins.contains(where: { $0 === plugin }) else { return }
        plugins.append(plugin)
        print("Plugin registrado: \(plugin.name)")
    }

    // MARK: - Carga del manifiesto

    /// Crea y registra los plugins de un producto a partir de sus tipos (el manifiesto).
    /// Antes comprueba que el producto es válido: cada plugin tiene los que requiere.
    /// Los crea en orden: primero los requeridos, luego los que dependen de ellos.
    func load(_ manifest: [FeaturePlugin.Type], config: AppConfig, library: BookListViewModel) throws {
        // 1. Cada plugin requerido tiene que estar en el manifiesto.
        for pluginType in manifest {
            for required in pluginType.requires where !manifest.contains(where: { $0 == required }) {
                throw PluginError.missingRequirement(plugin: "\(pluginType)", requires: "\(required)")
            }
        }

        // 2. Se crea, en cada vuelta, el primer plugin que ya tiene creados todos los que requiere.
        let context = PluginContext(config: config, library: library, registry: self)
        var pending = manifest
        while !pending.isEmpty {
            guard let index = pending.firstIndex(where: { $0.requires.allSatisfy(isLoaded) }) else {
                // Quedan plugins, pero todos esperan a otro: se requieren en círculo.
                throw PluginError.circularRequirement(plugins: pending.map { "\($0)" })
            }
            let pluginType = pending.remove(at: index)
            // Un tipo repetido en el manifiesto se crea una sola vez.
            if !isLoaded(pluginType) {
                register(pluginType.init(context: context))
            }
        }
    }

    /// Si ya hay un plugin de ese tipo.
    private func isLoaded(_ pluginType: FeaturePlugin.Type) -> Bool {
        plugins.contains { type(of: $0) == pluginType }
    }

    /// El plugin registrado de un tipo, si lo hay. Así un plugin llega a otro (requerido
    /// u opcional) sin que ninguno de los dos pase por el núcleo.
    func plugin<P: FeaturePlugin>(_ type: P.Type) -> P? {
        plugins.lazy.compactMap { $0 as? P }.first
    }

    /// El primer plugin que ofrece un dato a los demás (`PageProvider`, `RatingProvider`...).
    /// Quien lo pide no sabe qué característica lo cumple: nil si el producto no la lleva.
    func provider<P>(_ type: P.Type) -> P? {
        plugins.lazy.compactMap { $0 as? P }.first
    }

    /// Los plugins que quieren saber qué pasa con los libros.
    private var dataPlugins: [DataPlugin] {
        plugins.compactMap { $0 as? DataPlugin }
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

    // MARK: - Vistas de los plugins

    /// Los plugins que aportan vistas, en orden de registro.
    private var viewPlugins: [any ViewPlugin] {
        plugins.compactMap { $0 as? any ViewPlugin }
    }

    /// Los plugins de vista activos.
    private var enabledViewPlugins: [any ViewPlugin] {
        viewPlugins.filter(\.isEnabled)
    }

    /// Lo que añaden a la fila de un libro los plugins activos.
    func bookRowViews(for book: Book) -> [PluginView] {
        enabledViewPlugins.compactMap { plugin in
            PluginView(id: plugin.name, plugin.bookRowView(for: book))
        }
    }

    /// Lo que añaden al detalle de un libro los plugins activos.
    func bookDetailViews(for book: Book) -> [PluginView] {
        enabledViewPlugins.compactMap { plugin in
            PluginView(id: plugin.name, plugin.bookDetailView(for: book))
        }
    }

    /// Los ajustes de todos los plugins, también de los apagados: así se pueden volver a encender.
    func settingsViews() -> [PluginView] {
        viewPlugins.compactMap { plugin in
            PluginView(id: plugin.name, plugin.settingsView())
        }
    }

    /// Lo que añaden encima de la lista de libros los plugins activos.
    func libraryViews() -> [PluginView] {
        enabledViewPlugins.compactMap { plugin in
            PluginView(id: plugin.name, plugin.libraryView())
        }
    }

    /// Los libros que se ven en la biblioteca: cada plugin activo aplica su filtro, en orden.
    /// Con un plugin apagado no se aplica su filtro, para que no esconda libros.
    func filteredBooks(_ books: [Book]) -> [Book] {
        enabledViewPlugins.reduce(books) { visible, plugin in
            plugin.filterBooks(visible)
        }
    }

    /// Las pantallas propias de los plugins activos, para la barra lateral.
    func screens() -> [PluginScreen] {
        enabledViewPlugins.compactMap { plugin in
            guard let title = plugin.screenTitle else { return nil }
            return PluginScreen(
                pluginName: plugin.name,
                title: title,
                systemImage: plugin.screenSystemImage,
                view: AnyView(plugin.screenView())
            )
        }
    }

    /// La pantalla de un plugin a partir de su etiqueta en la barra lateral.
    func screen(tag: String?) -> PluginScreen? {
        screens().first { $0.tag == tag }
    }

    /// Capas de portada aportadas por los plugins activos para un libro.
    func bookCoverViews(for bookID: UUID, width: CGFloat, height: CGFloat) -> [PluginView] {
        enabledViewPlugins.compactMap { plugin in
            guard let coverView = plugin.bookCoverView(for: bookID, width: width, height: height) else {
                return nil
            }
            return PluginView(id: plugin.name, coverView)
        }
    }
}

/// Una vista aportada por un plugin, lista para un `ForEach`.
struct PluginView: Identifiable {
    /// El nombre del plugin: no hay dos iguales.
    let id: String
    /// Vistas de tipos distintos guardadas con un tipo común (borrado de tipo).
    let view: AnyView

    /// nil si el plugin no aporta nada en ese punto (su vista es EmptyView),
    /// para no dejar huecos vacíos en listas y formularios.
    init?(id: String, _ view: some View) {
        guard !(view is EmptyView) else { return nil }
        self.id = id
        self.view = AnyView(view)
    }
}

/// La pantalla propia de un plugin, para la barra lateral.
struct PluginScreen: Identifiable {
    /// Valor de su enlace en la barra lateral ("plugin:" y el nombre del plugin),
    /// distinto de los del núcleo ("biblioteca", "ajustes"...).
    ///
    /// Es también su `id` a propósito: dentro de un `List(selection:)`, el `ForEach`
    /// etiqueta cada fila con el id de su elemento, y esa etiqueta es la que llega a la
    /// selección. Si id y valor del enlace fueran distintos, al pulsar la pantalla la
    /// selección no coincidiría con ninguna y no se abriría.
    let id: String
    let title: String
    let systemImage: String
    let view: AnyView

    init(pluginName: String, title: String, systemImage: String, view: AnyView) {
        id = "plugin:" + pluginName
        self.title = title
        self.systemImage = systemImage
        self.view = view
    }

    var tag: String { id }
}
