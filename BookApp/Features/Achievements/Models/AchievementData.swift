#if Logros
import Foundation

/// Datos persistidos de O2 Logros e insignias en `achievements.json`.
/// Guarda los identificadores de los logros ya desbloqueados para que no vuelvan a bloquearse.
struct AchievementData: Codable, Equatable {
    var unlockedIDs: Set<String> = []
}
#endif
