/// Contrato de almacenamiento del Core: los libros. El ViewModel solo conoce este
/// protocolo, así que se puede cambiar dónde se guardan los libros sin tocarlo.
///
/// Los datos de cada característica (progreso, notas, valoraciones...) no van aquí:
/// cada plugin los guarda en su propio fichero, con su propio protocolo.
protocol StorageProvider {
    func loadBooks() async throws -> [Book]
    func saveBooks(books: [Book]) async throws
}
