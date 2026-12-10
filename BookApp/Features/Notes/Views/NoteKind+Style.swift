#if Notas
import SwiftUI

extension NoteKind {
    /// Icono que identifica visualmente el tipo de anotación.
    var systemImage: String {
        switch self {
        case .note:  return "note.text"
        case .quote: return "quote.opening"
        }
    }

    /// Color distintivo para notas y citas (paleta BiblioGo).
    var color: Color {
        switch self {
        case .note:  return Color.bookAccent
        case .quote: return Color(red: 0.48, green: 0.34, blue: 0.46)
        }
    }
}
#endif
