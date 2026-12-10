import Foundation
import Testing
@testable import BookApp

/// Pruebas de la configuración. Cada una usa unos ajustes propios (no los de la app)
/// y las de esta suite van de una en una, porque comparten esos ajustes.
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

    @Test("La primera vez se ve todo")
    func everythingIsShownByDefault() {
        let config = AppConfig(defaults: defaults)

        #expect(config.showAuthors)
        #expect(config.showProgress)
        #expect(config.showRatings)
        #expect(config.showCategories)
    }

    @Test("Lo que se cambia se conserva al volver a abrir la app")
    func changesSurviveRelaunch() {
        let config = AppConfig(defaults: defaults)
        config.showAuthors = false
        config.showRatings = false

        // Una configuración nueva sobre los mismos ajustes: como al reiniciar la app.
        let reopened = AppConfig(defaults: defaults)

        #expect(reopened.showAuthors == false)
        #expect(reopened.showRatings == false)
        #expect(reopened.showProgress)
        #expect(reopened.showCategories)
    }

    @Test("Cada ajuste se guarda con su clave")
    func eachFlagHasItsKey() {
        let config = AppConfig(defaults: defaults)

        config.showProgress = false
        config.showCategories = false

        #expect(defaults.object(forKey: "showProgress") as? Bool == false)
        #expect(defaults.object(forKey: "showCategories") as? Bool == false)
        #expect(defaults.object(forKey: "showAuthors") == nil)
    }
}
