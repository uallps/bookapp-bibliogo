import SwiftUI

/// Fila de un libro. No conoce el ViewModel ni los plugins: recibe el libro, el flag
/// del autor y la acción, y debajo muestra lo que le dé el registro para este libro
/// (páginas, estrellas, categorías...): la fila no sabe de quién son.
struct BookRowView: View {
    let book: Book
    let showAuthors: Bool
    let advanceStatus: () -> Void

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        appleCardBody
#else
        openUIBody
#endif
    }

#if !canImport(SwiftOpenUI)
    private var appleCardBody: some View {
        HStack(alignment: .center, spacing: 14) {
            BookCoverView(bookID: book.id, title: book.title, author: book.author, width: 52, height: 74)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(book.status.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(book.status == .leyendo ? .white : Color.bookSageForeground(for: colorScheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(book.status == .leyendo ? Color.bookAccent : Color.bookSageSurface(for: colorScheme))
                        )
                }

                Text(book.title.isEmpty ? "Sin título" : book.title)
                    .font(.system(.headline, design: .serif))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if showAuthors, let author = book.author, !author.isEmpty {
                    Text(author)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                // Lo que añaden los plugins.
                ForEach(PluginRegistry.shared.bookRowViews(for: book)) { pluginView in
                    pluginView.view
                }
            }

            Spacer(minLength: 4)

            Button(action: advanceStatus) {
                Image(systemName: book.status.systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(book.status == .leyendo ? Color.bookAccentAdaptive(for: colorScheme) : book.status.color)
                    .frame(width: 34, height: 34)
                    .background(
                        Circle()
                            .fill(Color.bookSageSurface(for: colorScheme))
                    )
            }
            .buttonStyle(.plain)
            .help("Cambiar estado de lectura")
        }
        .biblioCard(scheme: colorScheme, cornerRadius: 16, padding: 14)
    }
#endif

    private var openUIBody: some View {
        HStack(spacing: 12) {
            Button(action: advanceStatus) {
                Image(systemName: book.status.systemImage)
                    .font(.title3)
                    .foregroundColor(book.status.color)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.headline)

                if showAuthors, let author = book.author {
                    Text(author)
                        .bookCaption()
                }

                Text(book.status.rawValue)
                    .bookCaption(color: book.status.color)

                // Lo que añaden los plugins.
                ForEach(PluginRegistry.shared.bookRowViews(for: book)) { pluginView in
                    pluginView.view
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// Una vista previa por caso. Cada una aparece como una pestaña en el lienzo de Xcode
// (en Linux y Windows solo se comprueba que compila).
#Preview("Leyendo") {
    BookRowView(
        book: Book(title: "El infinito en un junco", author: "Irene Vallejo", status: .leyendo),
        showAuthors: true,
        advanceStatus: {}
    )
    .padding()
}

#Preview("Terminado, sin autor") {
    BookRowView(
        book: Book(title: "Klara y el Sol", status: .terminado),
        showAuthors: true,
        advanceStatus: {}
    )
    .padding()
}
