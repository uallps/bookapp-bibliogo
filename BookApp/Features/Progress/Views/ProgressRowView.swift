#if Progreso
import SwiftUI

/// F1 Progreso en la fila de un libro: la barra y las páginas leídas.
struct ProgressRowView: View {
    let progress: ReadingProgress

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        VStack(alignment: .leading, spacing: 4) {
            BiblioProgressBar(
                progress: Double(progress.percentage) / 100.0,
                color: progress.color,
                height: 5
            )
            Text(String(progress.percentage) + "% · Pág. " + String(progress.currentPage)
                 + " de " + String(progress.totalPages))
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.top, 2)
#else
        Text(progressText)
            .bookCaption(color: progress.color)
#endif
    }

    /// Texto del progreso. Se monta como String para que el % se muestre tal cual
    /// en todas las plataformas.
    private var progressText: String {
        "Progreso: " + String(progress.percentage) + " % (" + String(progress.currentPage)
            + " de " + String(progress.totalPages) + " págs.)"
    }
}

extension ReadingProgress {
    /// Color del progreso: verde al terminar.
    var color: Color {
        percentage >= 100 ? Color(red: 0.20, green: 0.52, blue: 0.34) : Color.bookAccent
    }
}
#endif
