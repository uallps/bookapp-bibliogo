import Foundation

/// Un fichero JSON en la carpeta Documentos del usuario (o en otra carpeta, en las pruebas).
/// Lo usan el Core y los plugins para leer y escribir sus datos, cada uno en su fichero.
struct JSONFile {
    let url: URL

    /// - Parameters:
    ///   - name: el nombre del fichero (books.json, progress.json...).
    ///   - directory: dónde está. nil: la carpeta Documentos del usuario. Las pruebas le
    ///     pasan una carpeta temporal, para no tocar los datos de verdad.
    init(_ name: String, directory: URL? = nil) {
        let folder = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        url = folder.appendingPathComponent(name)
    }

    /// Lee el fichero. Si aún no existe, lanza un error (y quien lo llama se queda con
    /// sus datos de partida).
    func load<Value: Decodable>(_ type: Value.Type) throws -> Value {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(type, from: data)
    }

    /// Escribe el fichero entero, creando la carpeta si hace falta (la carpeta Documentos
    /// no existe en todos los sistemas, por ejemplo en un Linux mínimo).
    func save<Value: Encodable>(_ value: Value) throws {
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }
}
