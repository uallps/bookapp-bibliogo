import Foundation
import Testing
@testable import BookApp

// Plugins de mentira para probar el registro: solo importa qué requiere cada uno.

/// No requiere a nadie.
final class BasePlugin: FeaturePlugin {
    let name = "Base"
    init(context: PluginContext) {}
}

/// Requiere `BasePlugin` y, al crearse, lo busca en el contexto
/// (como la importación y la exportación buscan el de categorías).
final class ExtraPlugin: FeaturePlugin {
    static var requires: [FeaturePlugin.Type] { [BasePlugin.self] }
    let name = "Extra"
    /// El plugin requerido que encontró al crearse (nil, si aún no existía).
    let foundBase: BasePlugin?

    init(context: PluginContext) {
        foundBase = context.plugin(BasePlugin.self)
    }
}

/// Dos plugins que se requieren el uno al otro.
final class ChickenPlugin: FeaturePlugin {
    static var requires: [FeaturePlugin.Type] { [EggPlugin.self] }
    let name = "Gallina"
    init(context: PluginContext) {}
}

final class EggPlugin: FeaturePlugin {
    static var requires: [FeaturePlugin.Type] { [ChickenPlugin.self] }
    let name = "Huevo"
    init(context: PluginContext) {}
}

/// Pruebas del registro: cómo convierte un manifiesto (una lista de tipos) en los
/// plugins de un producto y cómo rechaza los productos que no son válidos.
@Suite("Registro: PluginRegistry", .serialized)
final class PluginRegistryTests {
    static let suiteName = "BookAppTests.PluginRegistry"
    let defaults: UserDefaults
    let config: AppConfig
    /// La biblioteca que reciben los plugins: con un espía, nunca toca books.json.
    let library: BookListViewModel

    init() {
        defaults = makeDefaults(Self.suiteName)
        config = AppConfig(defaults: defaults)
        library = BookListViewModel(storageProvider: SpyStorageProvider(), registry: PluginRegistry())
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    @Test("Un manifiesto vacío no crea ningún plugin")
    func emptyManifest() throws {
        let registry = PluginRegistry()

        try registry.load([], config: config, library: library)

        #expect(registry.plugins.isEmpty)
    }

    @Test("Crea un plugin por cada tipo del manifiesto")
    func createsThePlugins() throws {
        let registry = PluginRegistry()

        try registry.load([BasePlugin.self, ExtraPlugin.self], config: config, library: library)

        #expect(registry.plugins.map(\.name) == ["Base", "Extra"])
    }

    @Test("Crea antes el plugin requerido, aunque el manifiesto lo nombre después")
    func createsRequirementsFirst() throws {
        let registry = PluginRegistry()

        try registry.load([ExtraPlugin.self, BasePlugin.self], config: config, library: library)

        #expect(registry.plugins.map(\.name) == ["Base", "Extra"])
        // Al crearse, Extra ya encontró a Base en el contexto.
        let extra = try #require(registry.plugin(ExtraPlugin.self))
        #expect(extra.foundBase === registry.plugin(BasePlugin.self))
    }

    @Test("Rechaza un producto al que le falta un plugin requerido")
    func rejectsMissingRequirement() {
        let registry = PluginRegistry()

        #expect(throws: PluginError.missingRequirement(plugin: "ExtraPlugin", requires: "BasePlugin")) {
            try registry.load([ExtraPlugin.self], config: self.config, library: self.library)
        }
        // No se queda a medias: no ha creado ninguno.
        #expect(registry.plugins.isEmpty)
    }

    @Test("Rechaza los plugins que se requieren en círculo")
    func rejectsCircularRequirement() {
        let registry = PluginRegistry()

        #expect(throws: PluginError.circularRequirement(plugins: ["ChickenPlugin", "EggPlugin"])) {
            try registry.load([ChickenPlugin.self, EggPlugin.self], config: self.config, library: self.library)
        }
    }

    @Test("Un tipo repetido en el manifiesto se crea una sola vez")
    func duplicatesAreCreatedOnce() throws {
        let registry = PluginRegistry()

        try registry.load([BasePlugin.self, BasePlugin.self], config: config, library: library)

        #expect(registry.plugins.count == 1)
    }

    @Test("La importación y la exportación sin categorías no son un producto válido")
    func importAndExportRequireCategories() {
#if Importacion
        #expect(throws: PluginError.missingRequirement(plugin: "ImportPlugin", requires: "CategoryPlugin")) {
            try PluginRegistry().load([ImportPlugin.self], config: self.config, library: self.library)
        }
#endif
#if Exportacion
        #expect(throws: PluginError.missingRequirement(plugin: "ExportPlugin", requires: "CategoryPlugin")) {
            try PluginRegistry().load([ExportPlugin.self], config: self.config, library: self.library)
        }
#endif
    }

    @Test("Busca un plugin por su tipo; si el producto no lo lleva, nil")
    func findsPluginsByType() throws {
        let registry = PluginRegistry()

        try registry.load([BasePlugin.self], config: config, library: library)

        #expect(registry.plugin(BasePlugin.self) != nil)
        #expect(registry.plugin(ExtraPlugin.self) == nil)
    }

    // La prueba que más importa en una línea de productos: se ejecuta una vez por
    // producto (swift test --traits Balance...), así que revisa el manifiesto de cada uno.
    @Test("El manifiesto de este producto es válido y lleva sus plugins, en orden")
    func productManifestIsValid() throws {
        let registry = PluginRegistry()

        try registry.load(PluginManifest.plugins, config: config, library: library)

        // Primero las comunes que lleve (F1–F5) y después las originales, en el orden del
        // manifiesto. El producto Base no lleva ninguna: solo el Core.
        var expected: [String] = []
#if Progreso
        expected.append("Progreso")
#endif
#if Notas
        expected.append("Notas y citas")
#endif
#if Categorias
        expected.append("Categorías")
#endif
#if Valoraciones
        expected.append("Valoraciones")
#endif
#if Estadisticas
        expected.append("Estadísticas")
#endif
#if Sugerencia
        expected.append("Sugerencia de próxima lectura")
#endif
#if Logros
        expected.append("Logros e insignias")
#endif
#if Importacion
        expected.append("Importación")
#endif
#if ResumenAnual
        expected.append("Resumen anual")
#endif
#if Autores
        expected.append("Autores")
#endif
#if Sagas
        expected.append("Sagas")
#endif
#if Portadas
        expected.append("Portadas")
#endif
#if ColaLectura
        expected.append("Cola de lectura")
#endif
#if Exportacion
        expected.append("Exportación")
#endif
#if Gastos
        expected.append("Gastos")
#endif
        #expect(registry.plugins.map(\.name) == expected)
    }

    @Test("En el producto, solo las características activas con pantalla la aportan a la barra lateral")
    func productScreens() throws {
        let registry = PluginRegistry()

        try registry.load(PluginManifest.plugins, config: config, library: library)

        // El producto Base (solo el Core) no añade ninguna pantalla; F5 Estadísticas es la
        // única común con pantalla propia.
        let titles = registry.screens().map(\.title)
        #expect(!titles.contains("Categorías"))
#if !Estadisticas && !Sugerencia && !Logros && !Importacion && !ResumenAnual && !Autores && !Sagas && !Portadas && !ColaLectura && !Exportacion && !Gastos
        #expect(titles.isEmpty)
#endif
        // El id de cada pantalla es su etiqueta en la barra lateral (si no, no se abre).
        for screen in registry.screens() {
            #expect(screen.id == screen.tag)
            #expect(registry.screen(tag: screen.tag)?.title == screen.title)
        }
    }
}
