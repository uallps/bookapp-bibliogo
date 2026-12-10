#if Logros
import Foundation

/// Catálogo y evaluador de logros de O2.
///
/// Los logros salen de dos sitios: los del Core (los libros de la biblioteca) están aquí,
/// y los de cada característica los propone la propia característica como metas
/// (`MilestoneProvider`), en su carpeta. Así Logros no nombra ninguna característica:
/// recoge las metas de las que haya en el producto y estén activas.
enum AchievementCatalog {

    /// Evalúa todos los logros aplicables al producto y devuelve su estado actual.
    /// Un logro figura como desbloqueado si se cumple ahora o si su id ya estaba en `unlockedIDs`.
    static func evaluate(
        library: BookListViewModel,
        unlockedIDs: Set<String> = [],
        registry: PluginRegistry = .shared
    ) -> [AchievementStatus] {
        var results = coreAchievements(books: library.books)

        // Las metas de las características del producto, en el orden del manifiesto.
        for provider in registry.plugins.compactMap({ $0 as? any MilestoneProvider }) {
            let feature = AchievementFeature(rawValue: provider.name)
            for milestone in provider.milestones {
                results.append(AchievementStatus(
                    definition: AchievementDefinition(
                        id: milestone.id,
                        title: milestone.title,
                        description: milestone.description,
                        systemImage: milestone.systemImage,
                        feature: feature,
                        target: milestone.target
                    ),
                    current: milestone.current
                ))
            }
        }

        results = results.map { status in
            AchievementStatus(
                definition: status.definition,
                current: status.current,
                isPreviouslyUnlocked: unlockedIDs.contains(status.id)
            )
        }

        // MARK: - O2 Logros (meta-logro)
        let unlockedSoFar = results.filter(\.isUnlocked).count
        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "o2_collector",
                title: "Cazador de insignias",
                description: "Desbloquea 5 logros de tu biblioteca.",
                systemImage: "trophy.fill",
                feature: .achievements,
                target: 5
            ),
            current: unlockedSoFar,
            isPreviouslyUnlocked: unlockedIDs.contains("o2_collector")
        ))

        return results
    }

    /// Los logros del Core: van en todos los productos que llevan Logros.
    private static func coreAchievements(books: [Book]) -> [AchievementStatus] {
        let finishedCount = books.filter { $0.status == .terminado }.count
        return [
            AchievementStatus(
                definition: AchievementDefinition(
                    id: "core_first_book",
                    title: "Primer volumen",
                    description: "Añade al menos un libro a tu biblioteca.",
                    systemImage: "book.closed.fill",
                    feature: .core,
                    target: 1
                ),
                current: books.count
            ),
            AchievementStatus(
                definition: AchievementDefinition(
                    id: "core_first_finished",
                    title: "Primera meta",
                    description: "Termina tu primer libro.",
                    systemImage: "checkmark.seal.fill",
                    feature: .core,
                    target: 1
                ),
                current: finishedCount
            ),
            AchievementStatus(
                definition: AchievementDefinition(
                    id: "core_five_finished",
                    title: "Lector constante",
                    description: "Completa 5 libros en tu biblioteca.",
                    systemImage: "books.vertical.fill",
                    feature: .core,
                    target: 5
                ),
                current: finishedCount
            ),
            AchievementStatus(
                definition: AchievementDefinition(
                    id: "core_ten_books",
                    title: "Estantería viva",
                    description: "Reúne 10 libros en tu colección.",
                    systemImage: "building.columns.fill",
                    feature: .core,
                    target: 10
                ),
                current: books.count
            ),
        ]
    }
}
#endif
