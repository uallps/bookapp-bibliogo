#if Valoraciones
import SwiftUI

/// F4 Valoraciones en la fila de un libro: la media y cuántas valoraciones tiene.
struct RatingBadge: View {
    let average: Double
    let count: Int

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .foregroundColor(.bookStar)
                .font(.system(size: 9))
            Text(ratingText)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.bookStar)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(Color.bookStarSurface(for: colorScheme))
        )
#else
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .foregroundColor(.bookStar)
            Text(ratingText)
                .bookCaption(color: .bookStar)
        }
#endif
    }

    /// La media con un decimal y el número de valoraciones: "4.5 (2)".
    private var ratingText: String {
        String(format: "%.1f (%d)", average, count)
    }
}
#endif
