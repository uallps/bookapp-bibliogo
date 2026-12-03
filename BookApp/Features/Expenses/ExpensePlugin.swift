#if Gastos
    import SwiftUI
    import Observation

    /// Plugin de O10 Gasto en libros: aporta navegación, sección en detalle, etiqueta en fila
    /// y persistencia independiente (limpiando el gasto al borrar un libro).
    @Observable
    final class ExpensePlugin: DataPlugin, NavigationPlugin, BookDetailPlugin, BookRowPlugin {
        let name = "Gastos"
        let navigationID = "gastos"
        let title = "Gastos"
        let appleIcon = "eurosign.circle.fill"
        let openUIIcon = "tag"

        private(set) var expenses: [BookExpense] = [] {
            didSet { save() }
        }

        @ObservationIgnored private let storageProvider: ExpenseStorageProvider
        @ObservationIgnored private var loaded = false

        init(storageProvider: ExpenseStorageProvider = JSONExpenseStorageProvider()) {
            self.storageProvider = storageProvider
            Task { await loadExpenses() }
        }

        func loadExpenses() async {
            guard !loaded else { return }
            loaded = true
            if let loaded = try? await storageProvider.loadExpenses() { expenses = loaded }
        }

        func expense(for bookID: UUID) -> BookExpense? { expenses.first { $0.bookID == bookID } }

        func setExpense(_ newExpense: BookExpense) {
            let item = BookExpense(
                bookID: newExpense.bookID, price: newExpense.price,
                purchaseYear: newExpense.purchaseYear)
            if let i = expenses.firstIndex(where: { $0.bookID == item.bookID }) {
                expenses[i] = item
            } else {
                expenses.append(item)
            }
        }

        func removeExpense(for bookID: UUID) { expenses.removeAll { $0.bookID == bookID } }

        var totalSpent: Double { expenses.reduce(0) { $0 + $1.price } }
        var averagePrice: Double { expenses.isEmpty ? 0 : totalSpent / Double(expenses.count) }
        func totalSpent(in year: Int) -> Double {
            expenses.filter { $0.purchaseYear == year }.reduce(0) { $0 + $1.price }
        }

        var yearlySummaries: [YearlyExpenseSummary] {
            Dictionary(grouping: expenses, by: \.purchaseYear)
                .map {
                    YearlyExpenseSummary(
                        year: $0.key, totalAmount: $0.value.reduce(0) { $0 + $1.price },
                        bookCount: $0.value.count)
                }
                .sorted { $0.year > $1.year }
        }

        // MARK: - Puntos de extensión UI y DataPlugin

        func makeDestination(viewModel: BookListViewModel) -> AnyView {
            AnyView(ExpensesView(plugin: self, books: viewModel.books))
        }

        func makeDetailSection(for book: Book) -> AnyView {
            AnyView(
                ExpenseSection(
                    bookID: book.id,
                    expense: Binding(
                        get: { self.expense(for: book.id) },
                        set: { $0.map(self.setExpense) ?? self.removeExpense(for: book.id) }
                    )
                )
            )
        }

        func rowBadgeText(for book: Book) -> String? {
            expense(for: book.id).map { BookExpense.formatCurrency($0.price) }
        }

        func willDeleteBook(_ book: Book) { removeExpense(for: book.id) }

        private func save() {
            let current = expenses
            Task { try? await storageProvider.saveExpenses(current) }
        }
    }
#endif
