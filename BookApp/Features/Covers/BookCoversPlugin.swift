#if Portadas
import SwiftUI
import Observation

/// Plugin de O7 Foto de la portada.
/// Descarga automáticamente la portada desde internet cuando se abre un libro sin ella
/// y permite cambiarla manualmente desde el detalle (`bookDetailView(for:)`).
@Observable
final class BookCoversPlugin: DataPlugin, ViewPlugin {
    let name = "Portadas"

    private(set) var entries: [BookCoverEntry] = [] {
        didSet { saveEntries() }
    }

    /// Caché en memoria de bytes de imagen por `bookID` para renderizado inmediato.
    private(set) var imageDataByBookID: [UUID: Data] = [:]

    /// Libros que actualmente están buscando portada en internet.
    private(set) var loadingBookIDs: Set<UUID> = []

    /// Último mensaje de estado al buscar o cambiar la portada.
    var statusMessage: String?

    /// Libros ya intentados automáticamente para esa combinación `(título, autor)` sin éxito,
    /// para no repetir peticiones innecesarias en cada redibujo.
    @ObservationIgnored private var attemptedQueries: [UUID: String] = [:]
    @ObservationIgnored private let storageProvider: CoverStorageProvider
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    init(storageProvider: CoverStorageProvider = JSONCoverStorageProvider()) {
        self.storageProvider = storageProvider
        Task { await loadCovers() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init()
    }

    func loadCovers() async {
        if let existingTask = loadTask {
            await existingTask.value
            return
        }
        let task = Task {
            do {
                let loadedEntries = try await storageProvider.loadEntries()
                var cache: [UUID: Data] = [:]
                for entry in loadedEntries {
                    if let data = storageProvider.loadImageData(filename: entry.localFilename) {
                        cache[entry.bookID] = data
                    }
                }
                await MainActor.run {
                    self.imageDataByBookID = cache
                    self.entries = loadedEntries
                }
                print("Portadas cargadas: \(cache.count) imágenes de \(loadedEntries.count) entradas.")
            } catch {
                print("No se han cargado las portadas: \(error)")
            }
        }
        loadTask = task
        await task.value
    }

    /// Devuelve los datos de la imagen de portada para un libro por su `bookID`.
    func imageData(for bookID: UUID) -> Data? {
        imageDataByBookID[bookID]
    }

    func entry(for bookID: UUID) -> BookCoverEntry? {
        entries.first { $0.bookID == bookID }
    }

    func isLoading(_ bookID: UUID) -> Bool {
        loadingBookIDs.contains(bookID)
    }

    /// Guarda una imagen elegida manualmente por el usuario o descargada de internet.
    func setCover(data: Data, for book: Book, remoteURL: String? = nil, isCustom: Bool = false) {
        do {
            let filename = try storageProvider.saveImageData(data, for: book.id)
            let entry = BookCoverEntry(
                bookID: book.id,
                title: book.title,
                author: book.author,
                localFilename: filename,
                remoteURL: remoteURL,
                isCustom: isCustom
            )
            imageDataByBookID[book.id] = data
            var updated = entries
            updated.removeAll { $0.bookID == book.id }
            updated.append(entry)
            entries = updated
        } catch {
            print("No se pudo guardar la imagen de portada: \(error)")
        }
    }

    /// Elimina la portada de un libro.
    func removeCover(for bookID: UUID) {
        if let existing = entry(for: bookID) {
            storageProvider.deleteImage(filename: existing.localFilename)
        }
        imageDataByBookID.removeValue(forKey: bookID)
        entries.removeAll { $0.bookID == bookID }
    }

    /// Busca y descarga la portada desde internet por título y autor.
    @MainActor
    func fetchCoverFromInternet(for book: Book, isManual: Bool = true) async {
        let cleanTitle = book.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        guard !loadingBookIDs.contains(book.id) else { return }

        loadingBookIDs.insert(book.id)
        if isManual { statusMessage = nil }
        defer { loadingBookIDs.remove(book.id) }

        let sig = querySignature(for: book)
        attemptedQueries[book.id] = sig

        if let result = await CoverSearchService.fetchCover(title: book.title, author: book.author) {
            await MainActor.run {
                setCover(data: result.imageData, for: book, remoteURL: result.sourceURL, isCustom: false)
                if isManual {
                    statusMessage = "Portada actualizada desde internet."
                }
            }
            print("Portada descargada para «\(book.title)» (\(result.imageData.count) bytes): \(result.sourceURL)")
        } else {
            print("No se pudo descargar portada para «\(book.title)».")
            if isManual {
                await MainActor.run {
                    statusMessage = "No se encontró portada en internet para «\(book.title)»."
                }
            }
        }
    }

    /// Busca automáticamente la portada de un libro concreto al abrirlo si no tiene una
    /// o si cambió su título/autor y su portada anterior no era personalizada.
    @MainActor
    func syncCoverIfNeeded(for book: Book) async {
        await loadCovers()

        let cleanTitle = book.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, cleanTitle.lowercased() != "libro nuevo" else { return }

        let sig = querySignature(for: book)
        if let existing = entry(for: book.id) {
            if existing.isCustom { return }
            let existingSig = "\(existing.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())|\(existing.author?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "")"
            if existingSig == sig && imageData(for: book.id) != nil {
                return
            }
        }

        if attemptedQueries[book.id] == sig {
            return
        }

        await fetchCoverFromInternet(for: book, isManual: false)
    }

    // MARK: - DataPlugin

    func didDeleteBook(id: UUID) {
        attemptedQueries.removeValue(forKey: id)
        removeCover(for: id)
    }

    // MARK: - ViewPlugin

    func bookRowView(for book: Book) -> some View { EmptyView() }

    func bookDetailView(for book: Book) -> some View {
        CoverSection(book: book, coversPlugin: self)
    }

    func settingsView() -> some View { EmptyView() }
    func libraryView() -> some View { EmptyView() }
    func screenView() -> some View { EmptyView() }

    func bookCoverView(for bookID: UUID, width: CGFloat, height: CGFloat) -> AnyView? {
        AnyView(CoverThumbnailView(bookID: bookID, coversPlugin: self, width: width, height: height))
    }

    private func querySignature(for book: Book) -> String {
        let t = book.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let a = book.author?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return "\(t)|\(a)"
    }

    private func saveEntries() {
        let entries = entries
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            do {
                try await storageProvider.saveEntries(entries)
            } catch {
                print("No se han guardado las portadas: \(error)")
            }
        }
    }
}

/// Capa de portada reactiva que pinta la imagen real si el libro tiene portada guardada.
private struct CoverThumbnailView: View {
    let bookID: UUID
    var coversPlugin: BookCoversPlugin
    let width: CGFloat
    let height: CGFloat

    var body: some View {
#if !canImport(SwiftOpenUI)
        if let data = coversPlugin.imageData(for: bookID),
           let image = makeImage(from: data) {
            image
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: width, height: height)
        }
#endif
    }

#if !canImport(SwiftOpenUI)
    private func makeImage(from data: Data) -> Image? {
#if os(macOS)
        if let nsImage = NSImage(data: data) {
            return Image(nsImage: nsImage)
        }
#elseif os(iOS)
        if let uiImage = UIImage(data: data) {
            return Image(uiImage: uiImage)
        }
#endif
        return nil
    }
#endif
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension BookCoversPlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        return [
            Milestone(id: "o7_first_cover", title: "Juzgar por la portada",
                      description: "Añade o descarga la portada de al menos un libro.",
                      systemImage: "photo.fill", target: 1, current: entries.count),
        ]
    }
}
#endif
