/// Persistencia de los libros, XOR en el modelo de características: la app guarda en
/// una y solo una a la vez. Se elige en Ajustes. SwiftData solo existe en los sistemas
/// de Apple: en Linux y Windows la única opción es JSON.
enum StorageType: String, CaseIterable, Identifiable {
    case json = "JSON"
#if canImport(SwiftData)
    case swiftData = "SwiftData"
#endif

    var id: String { rawValue }

    /// El almacenamiento que corresponde a esta opción.
    func makeProvider() -> StorageProvider {
        switch self {
        case .json:
            return JSONStorageProvider()
#if canImport(SwiftData)
        case .swiftData:
            return SwiftDataStorageProvider.shared
#endif
        }
    }
}
