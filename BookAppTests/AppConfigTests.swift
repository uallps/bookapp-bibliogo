import Foundation
import Testing
@testable import BookApp

/// Pruebas de la configuración del Core. Cada una usa unos ajustes propios (no los de la
/// app) y las de esta suite van de una en una, porque comparten esos ajustes.
/// Los ajustes de cada característica se prueban con su plugin.
@Suite("Configuración: AppConfig", .serialized)
final class AppConfigTests {
    static let suiteName = "BookAppTests.AppConfig"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    @Test("La primera vez se ven los autores")
    func authorsAreShownByDefault() {
        #expect(AppConfig(defaults: defaults).showAuthors)
    }

    @Test("Lo que se cambia se conserva al volver a abrir la app")
    func changesSurviveRelaunch() {
        let config = AppConfig(defaults: defaults)
        config.showAuthors = false

        // Una configuración nueva sobre los mismos ajustes: como al reiniciar la app.
        let reopened = AppConfig(defaults: defaults)

        #expect(reopened.showAuthors == false)
        #expect(defaults.object(forKey: "showAuthors") as? Bool == false)
    }

    @Test("Los libros se guardan en JSON hasta que se elige otro almacenamiento, y se conserva")
    func storageTypeSurvivesRelaunch() {
        let config = AppConfig(defaults: defaults)
        #expect(config.storageType == .json)

        let last = StorageType.allCases.last!       // SwiftData en Apple; JSON en Linux y Windows
        config.storageType = last

        #expect(AppConfig(defaults: defaults).storageType == last)
    }
}
