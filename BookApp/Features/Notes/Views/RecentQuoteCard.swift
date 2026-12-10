#if Notas
import SwiftUI

/// F2 Notas y citas, encima de la biblioteca: la cita guardada más reciente.
struct RecentQuoteCard: View {
    let quote: BookNote
    /// El título de su libro (nil si el libro ya no está).
    let bookTitle: String?

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.bookAccentAdaptive(for: colorScheme))
                .frame(width: 3.5)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "quote.opening")
                        .font(.caption2)
                        .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                    Text("CITA GUARDADA RECIENTEMENTE")
                        .font(.caption2.weight(.bold))
                        .tracking(1.1)
                        .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                }

                Text("“" + quote.text + "”")
                    .font(.system(.body, design: .serif))
                    .italic()
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let bookTitle {
                    HStack {
                        Text(bookTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        Spacer()
                        if let page = quote.page {
                            Text("Pág. " + String(page))
                                .font(.caption2.weight(.medium))
                                .foregroundColor(Color.bookSageForeground(for: colorScheme))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.bookSageSurface(for: colorScheme)))
                        }
                    }
                }
            }
        }
        .biblioCard(scheme: colorScheme, cornerRadius: 18, padding: 18)
#else
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "quote.opening")
                    .font(.caption)
                    .foregroundColor(Color.bookAccent)
                Text("CITA GUARDADA RECIENTEMENTE")
                    .font(.caption)
                    .bold()
                    .foregroundColor(Color.bookAccent)
            }

            Text("“" + quote.text + "”")
                .font(.subheadline)
                .foregroundColor(.primary)
                .padding(.vertical, 2)

            if let bookTitle {
                HStack {
                    Text(bookTitle)
                        .font(.caption)
                        .bold()
                        .foregroundColor(.secondary)
                    Spacer()
                    if let page = quote.page {
                        Text("Pág. " + String(page))
                            .bookCaption()
                    }
                }
            }
        }
        .padding(.vertical, 4)
#endif
    }
}
#endif
