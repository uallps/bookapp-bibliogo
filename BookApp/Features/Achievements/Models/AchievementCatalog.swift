#if Logros
import Foundation

/// Catálogo y evaluador de logros de O2.
/// Construye únicamente los logros correspondientes a las características
/// incluidas en el producto actual (núcleo, comunes F1–F5 y originales compiladas).
enum AchievementCatalog {

    /// Evalúa todos los logros aplicables al producto y devuelve su estado actual.
    /// Un logro figura como desbloqueado si se cumple ahora o si su id ya estaba en `unlockedIDs`.
    static func evaluate(
        library: BookListViewModel,
        config: AppConfig,
        unlockedIDs: Set<String> = [],
        registry: PluginRegistry = .shared
    ) -> [AchievementStatus] {
        var results: [AchievementStatus] = []

        // MARK: - Núcleo (Biblioteca)
        let books = library.books
        let finishedCount = books.filter { $0.status == .terminado }.count

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "core_first_book",
                title: "Primer volumen",
                description: "Añade al menos un libro a tu biblioteca.",
                systemImage: "book.closed.fill",
                feature: .core,
                target: 1
            ),
            current: books.count
        ))

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "core_first_finished",
                title: "Primera meta",
                description: "Termina tu primer libro.",
                systemImage: "checkmark.seal.fill",
                feature: .core,
                target: 1
            ),
            current: finishedCount
        ))

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "core_five_finished",
                title: "Lector constante",
                description: "Completa 5 libros en tu biblioteca.",
                systemImage: "books.vertical.fill",
                feature: .core,
                target: 5
            ),
            current: finishedCount
        ))

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "core_ten_books",
                title: "Estantería viva",
                description: "Reúne 10 libros en tu colección.",
                systemImage: "building.columns.fill",
                feature: .core,
                target: 10
            ),
            current: books.count
        ))

        // MARK: - F1 Progreso
        if config.showProgress {
            let startedProgressCount = library.progress.filter { $0.currentPage > 0 }.count
            let totalPagesRead = library.progress.reduce(0) { $0 + max(0, $1.currentPage) }

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "f1_first_progress",
                    title: "Marcapáginas",
                    description: "Registra tu avance en al menos un libro.",
                    systemImage: "bookmark.fill",
                    feature: .progress,
                    target: 1
                ),
                current: startedProgressCount
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "f1_500_pages",
                    title: "Maratón de páginas",
                    description: "Acumula 500 páginas leídas entre tus lecturas.",
                    systemImage: "book.pages.fill",
                    feature: .progress,
                    target: 500
                ),
                current: totalPagesRead
            ))
        }

        // MARK: - F2 Notas y citas
        let notes = library.notes
        let quotesCount = notes.filter { $0.kind == .quote }.count

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "f2_first_note",
                title: "Primer apunte",
                description: "Guarda tu primera nota o cita literaria.",
                systemImage: "note.text",
                feature: .notes,
                target: 1
            ),
            current: notes.count
        ))

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "f2_three_quotes",
                title: "Cazador de citas",
                description: "Colecciona 3 citas de tus libros.",
                systemImage: "quote.opening",
                feature: .notes,
                target: 3
            ),
            current: quotesCount
        ))

        // MARK: - F3 Categorías
        if config.showCategories,
           let categoryPlugin = plugin(ofType: CategoryPlugin.self, in: registry) {
            let categorizedBooks = books.filter { !categoryPlugin.categories(for: $0.id).isEmpty }.count
            let categoriesCount = categoryPlugin.categories.count

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "f3_categorized_books",
                    title: "Bibliotecario",
                    description: "Clasifica al menos 3 libros con categorías.",
                    systemImage: "tag.fill",
                    feature: .categories,
                    target: 3
                ),
                current: categorizedBooks
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "f3_three_categories",
                    title: "Explorador de géneros",
                    description: "Cuenta con al menos 3 categorías en tu biblioteca.",
                    systemImage: "square.grid.2x2.fill",
                    feature: .categories,
                    target: 3
                ),
                current: categoriesCount
            ))
        }

        // MARK: - F4 Valoraciones
        if config.showRatings {
            let userReviews = library.reviews.filter(\.isUserReview)
            let fiveStarReviews = userReviews.filter { $0.rating == 5 }.count

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "f4_first_review",
                    title: "Crítico literario",
                    description: "Escribe tu primera valoración personal.",
                    systemImage: "star.bubble.fill",
                    feature: .ratings,
                    target: 1
                ),
                current: userReviews.count
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "f4_five_star",
                    title: "Obra maestra",
                    description: "Otorga 5 estrellas a un libro en tu valoración.",
                    systemImage: "star.fill",
                    feature: .ratings,
                    target: 1
                ),
                current: fiveStarReviews
            ))
        }

        // MARK: - F5 Estadísticas
        let stats = library.statistics
        let distinctStatuses = [stats.pendingCount, stats.readingCount, stats.completedCount].filter { $0 > 0 }.count

        results.append(AchievementStatus(
            definition: AchievementDefinition(
                id: "f5_balanced_reader",
                title: "Equilibrio lector",
                description: "Ten libros pendientes, en lectura y terminados al mismo tiempo.",
                systemImage: "chart.pie.fill",
                feature: .statistics,
                target: 3
            ),
            current: distinctStatuses
        ))

        // MARK: - O1 Sugerencia de próxima lectura
#if Sugerencia
        if let suggestionPlugin = plugin(ofType: SuggestionPlugin.self, in: registry), suggestionPlugin.isEnabled {
            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o1_suggestion_used",
                    title: "Déjate sorprender",
                    description: "Obtén una sugerencia de próxima lectura.",
                    systemImage: "sparkles",
                    feature: .suggestions,
                    target: 1
                ),
                current: suggestionPlugin.currentSuggestion != nil ? 1 : 0
            ))
        }
#endif

        // MARK: - O3 Importación
#if Importacion
        if let importPlugin = plugin(ofType: ImportPlugin.self, in: registry), importPlugin.isEnabled {
            // El contador del plugin, no su mensaje: el mensaje cambia al leer otro fichero.
            let didImport = importPlugin.importedCount > 0
            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o3_first_import",
                    title: "Nueva estantería",
                    description: "Importa libros desde un fichero CSV.",
                    systemImage: "square.and.arrow.down.fill",
                    feature: .libraryImport,
                    target: 1
                ),
                current: didImport ? 1 : 0
            ))
        }
#endif

        // MARK: - O4 Resumen anual
#if ResumenAnual
        if let annualPlugin = plugin(ofType: AnnualSummaryPlugin.self, in: registry), annualPlugin.isEnabled {
            let recordCount = annualPlugin.records.count
            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o4_annual_record",
                    title: "Año lector",
                    description: "Registra al menos un libro terminado en tu resumen anual.",
                    systemImage: "calendar.badge.checkmark",
                    feature: .annualSummary,
                    target: 1
                ),
                current: recordCount
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o4_three_annual_records",
                    title: "Temporada redonda",
                    description: "Completa 3 lecturas con fecha registrada.",
                    systemImage: "calendar",
                    feature: .annualSummary,
                    target: 3
                ),
                current: recordCount
            ))
        }
#endif

        // MARK: - O5 Autores
#if Autores
        if let authorPlugin = plugin(ofType: AuthorPlugin.self, in: registry), authorPlugin.isEnabled {
            let profileCount = authorPlugin.data.profiles.count
            let distinctAuthors = authorPlugin.authors.count

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o5_author_profile",
                    title: "Detrás de la pluma",
                    description: "Completa la ficha de al menos un autor.",
                    systemImage: "person.text.rectangle.fill",
                    feature: .authors,
                    target: 1
                ),
                current: profileCount
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o5_three_authors",
                    title: "Voces diversas",
                    description: "Reúne libros de al menos 3 autores distintos.",
                    systemImage: "person.3.fill",
                    feature: .authors,
                    target: 3
                ),
                current: distinctAuthors
            ))
        }
#endif

        // MARK: - O6 Sagas y series
#if Sagas
        if let sagaPlugin = plugin(ofType: SagaPlugin.self, in: registry), sagaPlugin.isEnabled {
            let sagaCount = sagaPlugin.data.sagas.count
            let completedSagasCount = sagaPlugin.completedSagas(books: books).count

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o6_first_saga",
                    title: "En serie",
                    description: "Crea o agrupa libros en tu primera saga.",
                    systemImage: "books.vertical.circle.fill",
                    feature: .sagas,
                    target: 1
                ),
                current: sagaCount
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o6_completed_saga",
                    title: "Saga completada",
                    description: "Termina todos los libros de una saga.",
                    systemImage: "rosette",
                    feature: .sagas,
                    target: 1
                ),
                current: completedSagasCount
            ))
        }
#endif

        // MARK: - O7 Portadas
#if Portadas
        if let coversPlugin = plugin(ofType: BookCoversPlugin.self, in: registry), coversPlugin.isEnabled {
            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o7_first_cover",
                    title: "Juzgar por la portada",
                    description: "Añade o descarga la portada de al menos un libro.",
                    systemImage: "photo.fill",
                    feature: .covers,
                    target: 1
                ),
                current: coversPlugin.entries.count
            ))
        }
#endif

        // MARK: - O8 Cola de lectura
#if ColaLectura
        if let queuePlugin = plugin(ofType: ReadingQueuePlugin.self, in: registry), queuePlugin.isEnabled {
            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o8_queue_planner",
                    title: "Planificador",
                    description: "Prepara al menos 2 libros en tu cola de lectura.",
                    systemImage: "list.number",
                    feature: .readingQueue,
                    target: 2
                ),
                current: queuePlugin.data.orderedBookIDs.count
            ))
        }
#endif

        // MARK: - O9 Exportación
#if Exportacion
        if let exportPlugin = plugin(ofType: ExportPlugin.self, in: registry), exportPlugin.isEnabled {
            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o9_first_export",
                    title: "Copia de seguridad",
                    description: "Exporta tu biblioteca a CSV o Markdown.",
                    systemImage: "square.and.arrow.up.fill",
                    feature: .export,
                    target: 1
                ),
                current: exportPlugin.lastExportedURLs.isEmpty ? 0 : 1
            ))
        }
#endif

        // MARK: - O10 Gasto en libros
#if Gastos
        if let expensePlugin = plugin(ofType: ExpensePlugin.self, in: registry), expensePlugin.isEnabled {
            let expenseCount = expensePlugin.expenses.count
            let totalSpent = Int(expensePlugin.expenses.reduce(0) { $0 + max(0, $1.price) })

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o10_first_expense",
                    title: "Presupuesto lector",
                    description: "Registra el precio de al menos un libro.",
                    systemImage: "eurosign.circle.fill",
                    feature: .expenses,
                    target: 1
                ),
                current: expenseCount
            ))

            results.append(AchievementStatus(
                definition: AchievementDefinition(
                    id: "o10_fifty_spent",
                    title: "Inversión cultural",
                    description: "Alcanza 50 € invertidos en tus libros.",
                    systemImage: "banknote.fill",
                    feature: .expenses,
                    target: 50
                ),
                current: totalSpent
            ))
        }
#endif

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

    private static func plugin<T: FeaturePlugin>(ofType type: T.Type, in registry: PluginRegistry) -> T? {
        registry.plugin(type)
    }
}
#endif
