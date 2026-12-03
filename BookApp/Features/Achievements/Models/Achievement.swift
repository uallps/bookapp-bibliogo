#if Logros
import Foundation

/// Origen (característica) al que pertenece un logro.
/// Solo se muestran los logros cuyas características están incluidas y activas en el producto.
enum AchievementFeature: String, CaseIterable, Identifiable {
    case core = "Biblioteca"
    case progress = "Progreso"
    case notes = "Notas y citas"
    case categories = "Categorías"
    case ratings = "Valoraciones"
    case statistics = "Estadísticas"
    case suggestions = "Sugerencias"
    case authors = "Autores"
    case sagas = "Sagas"
    case covers = "Portadas"
    case readingQueue = "Cola de lectura"
    case achievements = "Logros"

    var id: String { rawValue }
}

/// Definición estática de un logro o insignia.
struct AchievementDefinition: Identifiable {
    let id: String
    let title: String
    let description: String
    let systemImage: String
    let feature: AchievementFeature
    let target: Int
}

/// Estado evaluado de un logro para mostrar en pantalla.
struct AchievementStatus: Identifiable {
    let definition: AchievementDefinition
    let current: Int

    var id: String { definition.id }
    var target: Int { definition.target }
    var isUnlocked: Bool { current >= target }

    /// Avance acotado entre 0 y 1 para barras de progreso.
    var progressRatio: Double {
        guard target > 0 else { return 1 }
        return min(1.0, max(0.0, Double(current) / Double(target)))
    }

    var clampedCurrent: Int {
        min(current, target)
    }
}
#endif
