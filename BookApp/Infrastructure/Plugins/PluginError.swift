/// Por qué un manifiesto no es un producto válido.
enum PluginError: Error, Equatable, CustomStringConvertible {
    /// Un plugin requiere otro que el producto no lleva.
    case missingRequirement(plugin: String, requires: String)
    /// Dos o más plugins se requieren entre sí: no hay por cuál empezar.
    case circularRequirement(plugins: [String])

    var description: String {
        switch self {
        case .missingRequirement(let plugin, let requires):
            return plugin + " requiere " + requires + ", que no está en el manifiesto del producto"
        case .circularRequirement(let plugins):
            return "Estos plugins se requieren entre sí: " + plugins.joined(separator: ", ")
        }
    }
}
