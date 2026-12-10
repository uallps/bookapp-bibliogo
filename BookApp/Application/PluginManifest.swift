/// El manifiesto del producto: los plugins que lleva, uno por característica elegida.
/// Sin traits (producto Base) está vacío: la app es solo el Core.
/// Es el único sitio del código que nombra los plugins. Aquí solo hay tipos: los
/// crea el registro, en el orden que piden sus dependencias (`requires`).
///
/// Añadir una característica a la línea es añadir aquí un bloque `#if`.
enum PluginManifest {
    static var plugins: [FeaturePlugin.Type] {
        var plugins: [FeaturePlugin.Type] = []
#if Progreso
        plugins.append(ProgressPlugin.self)         // F1 Progreso
#endif
#if Notas
        plugins.append(NotesPlugin.self)            // F2 Notas y citas
#endif
#if Categorias
        plugins.append(CategoryPlugin.self)         // F3 Categorías
#endif
#if Valoraciones
        plugins.append(RatingsPlugin.self)          // F4 Valoraciones
#endif
#if Estadisticas
        plugins.append(StatisticsPlugin.self)       // F5 Estadísticas
#endif
#if Sugerencia
        plugins.append(SuggestionPlugin.self)       // O1 Sugerencia
#endif
#if Logros
        plugins.append(AchievementPlugin.self)      // O2 Logros
#endif
#if Importacion
        plugins.append(ImportPlugin.self)           // O3 Importación (requiere F3 Categorías)
#endif
#if ResumenAnual
        plugins.append(AnnualSummaryPlugin.self)    // O4 Resumen anual
#endif
#if Autores
        plugins.append(AuthorPlugin.self)           // O5 Autores
#endif
#if Sagas
        plugins.append(SagaPlugin.self)             // O6 Sagas y series
#endif
#if Portadas
        plugins.append(BookCoversPlugin.self)       // O7 Portadas
#endif
#if ColaLectura
        plugins.append(ReadingQueuePlugin.self)     // O8 Cola de lectura
#endif
#if Exportacion
        plugins.append(ExportPlugin.self)           // O9 Exportación (requiere F3 Categorías)
#endif
#if Gastos
        plugins.append(ExpensePlugin.self)          // O10 Gasto en libros
#endif
        return plugins
    }
}

// Restricciones del modelo de características comprobadas al compilar.
// La sugerencia aleatoria es una opción del XOR de O1: sin O1 no tiene sentido.
// (En Package.swift el trait SugerenciaAleatoria ya activa Sugerencia; esto lo
// comprueba también en Xcode, donde las condiciones se escriben a mano.)
#if SugerenciaAleatoria && !Sugerencia
#error("Producto no válido: la sugerencia aleatoria requiere la característica Sugerencia")
#endif

// «O3 Importación requiere F3 Categorías» y «O9 Exportación requiere F3 Categorías».
// En Package.swift activar la original ya activa Categorías; esto lo comprueba en Xcode.
#if (Importacion || Exportacion) && !Categorias
#error("Producto no válido: la importación y la exportación requieren la característica Categorías")
#endif
