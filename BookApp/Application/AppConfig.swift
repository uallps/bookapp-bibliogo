import Foundation
import Observation

/// Feature flags en ejecución del Core: qué muestra la app.
/// Es configuración de la aplicación, no datos de los libros. Cada flag se guarda en
/// UserDefaults al cambiar, así que se conserva al cerrar y volver a abrir la app.
///
/// Solo lleva los ajustes del Core: cada característica guarda el suyo en su plugin y lo enseña en Ajustes con su `settingsView()`.
@Observable
final class AppConfig {
    /// El autor es un atributo opcional del Core: este flag solo decide si se ve en la lista.
    var showAuthors: Bool {
        didSet { store(showAuthors, forKey: "showAuthors") }
    }
    /// Persistencia de los libros (XOR: JSON o SwiftData). Por defecto, JSON.
    var storageType: StorageType {
        didSet { store(storageType.rawValue, forKey: "storageType") }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showAuthors = defaults.object(forKey: "showAuthors") as? Bool ?? true
        storageType = StorageType(rawValue: defaults.string(forKey: "storageType") ?? "") ?? .json
    }

    private func store(_ value: Any, forKey key: String) {
        defaults.set(value, forKey: key)
        // En Linux y Windows, UserDefaults escribe en disco más tarde: lo forzamos ya.
        defaults.synchronize()
    }
}
