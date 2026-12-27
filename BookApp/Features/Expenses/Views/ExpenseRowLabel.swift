#if Gastos
import SwiftUI

extension BookExpense {
    /// O10: icono de los gastos (fila, ajuste y barra lateral).
#if !canImport(SwiftOpenUI)
    static let systemImage = "eurosign.circle"
#else
    static let systemImage = "tag"
#endif
}

/// O10 Gasto en libros en la fila de un libro: por ejemplo "18.50 €".
struct ExpenseRowLabel: View {
    let text: String

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        HStack(spacing: 4) {
            Image(systemName: BookExpense.systemImage)
                .font(.system(size: 9))
            Text(verbatim: text)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
        }
        .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
#else
        HStack(spacing: 3) {
            Image(systemName: BookExpense.systemImage)
                .foregroundColor(Color.bookAccent)
            Text(text)
                .bookCaption(color: Color.bookAccent)
        }
#endif
    }
}
#endif
