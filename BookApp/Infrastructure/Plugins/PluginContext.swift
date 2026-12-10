/// Lo que el registro entrega a cada plugin al crearlo: la configuración de la app,
/// la biblioteca y la forma de pedir los plugins de los que depende.
struct PluginContext {
    /// Los ajustes de la app.
    let config: AppConfig
    /// La biblioteca (el ViewModel): los plugins que necesitan los libros, o cambiarlos.
    let library: BookListViewModel
    /// El registro que está creando el plugin.
    let registry: PluginRegistry

    /// Un plugin ya creado, por su tipo. El registro crea antes los plugins requeridos,
    /// así que un plugin siempre encuentra aquí los que ha declarado en `requires`.
    func plugin<P: FeaturePlugin>(_ type: P.Type) -> P? {
        registry.plugin(type)
    }
}
