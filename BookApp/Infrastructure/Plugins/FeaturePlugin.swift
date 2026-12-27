/// Lo que tiene todo plugin: una característica que se añade a la app sin que el
/// núcleo (modelo, ViewModel y vistas de la lista) sepa cuál es.
protocol FeaturePlugin: AnyObject {
    /// Los plugins que este necesita para funcionar: la restricción «requiere» del
    /// modelo de características, escrita en el código. Por defecto, ninguno.
    static var requires: [FeaturePlugin.Type] { get }

    /// Al plugin lo crea el registro, no la app: le pasa el contexto con lo que necesita.
    init(context: PluginContext)

    /// Nombre del plugin, para los mensajes.
    var name: String { get }
}

extension FeaturePlugin {
    /// Un plugin que no dice nada no requiere ningún otro.
    static var requires: [FeaturePlugin.Type] { [] }
}
