#if Logros
import Foundation

/// Característica a la que pertenece un logro: la biblioteca (Core), los propios logros
/// o la característica que propuso la meta (su nombre de plugin). Los logros no conocen
/// la lista de características: solo ven las que hay en el producto.
struct AchievementFeature: Hashable, Identifiable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    var id: String { rawValue }

    /// Los logros del Core: los libros de la biblioteca.
    static let core = AchievementFeature(rawValue: "Biblioteca")
    /// El meta-logro de O2: conseguir varios logros.
    static let achievements = AchievementFeature(rawValue: "Logros")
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
    let isPreviouslyUnlocked: Bool

    init(definition: AchievementDefinition, current: Int, isPreviouslyUnlocked: Bool = false) {
        self.definition = definition
        self.current = current
        self.isPreviouslyUnlocked = isPreviouslyUnlocked
    }

    var id: String { definition.id }
    var target: Int { definition.target }
    /// Un logro cuenta como desbloqueado si se cumple ahora o ya se cumplió antes.
    var isUnlocked: Bool { isPreviouslyUnlocked || current >= target }

    /// Avance acotado entre 0 y 1 para barras de progreso.
    var progressRatio: Double {
        if isUnlocked { return 1.0 }
        guard target > 0 else { return 1.0 }
        return min(1.0, max(0.0, Double(current) / Double(target)))
    }

    var clampedCurrent: Int {
        isUnlocked ? target : min(current, target)
    }
}
#endif
