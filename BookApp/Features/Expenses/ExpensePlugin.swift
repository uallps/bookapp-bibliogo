#if Gastos
import SwiftUI
import Observation

/// Plugin de O10 Gasto en libros: precio de cada libro, gasto por año, ajuste «Mostrar gastos»
/// y limpieza automática al borrar un libro.
@Observable
final class ExpensePlugin: DataPlugin, ViewPlugin {
    let name = "Gastos"

    private(set) var expenses: [BookExpense] = [] {
        didSet { save() }
    }

    /// El ajuste «Mostrar gastos». Es del plugin, no de AppConfig.
    var showExpenses: Bool {
        didSet {
            defaults.set(showExpenses, forKey: Self.showExpensesKey)
            defaults.synchronize()
        }
    }

    @ObservationIgnored private let library: BookListViewModel
    @ObservationIgnored private let storageProvider: ExpenseStorageProvider
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loaded = false

    /// El último guardado lanzado; cada uno espera al anterior (como en el ViewModel).
    @ObservationIgnored private(set) var lastSave: Task<Void, Never>?

    private static let showExpensesKey = "showExpenses"

    init(library: BookListViewModel,
         storageProvider: ExpenseStorageProvider = JSONExpenseStorageProvider(),
         defaults: UserDefaults = .standard) {
        self.library = library
        self.storageProvider = storageProvider
        self.defaults = defaults
        showExpenses = defaults.object(forKey: Self.showExpensesKey) as? Bool ?? true
        Task { await loadExpenses() }
    }

    /// El que usa el registro al cargar el manifiesto del producto.
    convenience init(context: PluginContext) {
        self.init(library: context.library)
    }

    func loadExpenses() async {
        guard !loaded else { return }
        loaded = true
        if let loaded = try? await storageProvider.loadExpenses() { expenses = loaded }
    }

    var books: [Book] { library.books }

    func expense(for bookID: UUID) -> BookExpense? { expenses.first { $0.bookID == bookID } }

    func setExpense(_ newExpense: BookExpense) {
        let item = BookExpense(bookID: newExpense.bookID, price: newExpense.price, purchaseYear: newExpense.purchaseYear)
        if let i = expenses.firstIndex(where: { $0.bookID == item.bookID }) {
            expenses[i] = item
        } else {
            expenses.append(item)
        }
    }

    func removeExpense(for bookID: UUID) { expenses.removeAll { $0.bookID == bookID } }

    var totalSpent: Double { expenses.reduce(0) { $0 + $1.price } }
    var averagePrice: Double { expenses.isEmpty ? 0 : totalSpent / Double(expenses.count) }
    func totalSpent(in year: Int) -> Double { expenses.filter { $0.purchaseYear == year }.reduce(0) { $0 + $1.price } }

    var yearlySummaries: [YearlyExpenseSummary] {
        Dictionary(grouping: expenses, by: \.purchaseYear)
            .map { YearlyExpenseSummary(year: $0.key, totalAmount: $0.value.reduce(0) { $0 + $1.price }, bookCount: $0.value.count) }
            .sorted { $0.year > $1.year }
    }

    // MARK: - DataPlugin

    func willDeleteBook(_ book: Book) { removeExpense(for: book.id) }

    // MARK: - ViewPlugin

    var isEnabled: Bool { showExpenses }

    @ViewBuilder
    func bookRowView(for book: Book) -> some View {
        if let exp = expense(for: book.id) {
            ExpenseRowLabel(text: BookExpense.formatCurrency(exp.price))
        }
    }

    func bookDetailView(for book: Book) -> some View {
        ExpenseSection(
            bookID: book.id,
            expense: Binding(
                get: { self.expense(for: book.id) },
                set: { $0.map(self.setExpense) ?? self.removeExpense(for: book.id) }
            )
        )
    }

    func settingsView() -> some View {
        FeatureToggle(
            title: "Mostrar gastos",
            subtitle: "Precio de cada libro y gasto acumulado por año",
            systemImage: BookExpense.systemImage,
            isOn: Binding(
                get: { self.showExpenses },
                set: { self.showExpenses = $0 }
            )
        )
    }

    func libraryView() -> EmptyView { EmptyView() }

    var screenTitle: String? { "Gastos" }
    var screenSystemImage: String { BookExpense.systemImage }

    func screenView() -> some View {
        ExpensesView(plugin: self)
    }

    private func save() {
        let current = expenses
        let previous = lastSave
        lastSave = Task {
            await previous?.value
            try? await storageProvider.saveExpenses(current)
        }
    }
}

// MARK: - MilestoneProvider: las metas que propone esta característica

extension ExpensePlugin: MilestoneProvider {
    var milestones: [Milestone] {
        guard isEnabled else { return [] }
        let totalSpent = Int(expenses.reduce(0) { $0 + max(0, $1.price) })
        return [
            Milestone(id: "o10_first_expense", title: "Presupuesto lector",
                      description: "Registra el precio de al menos un libro.",
                      systemImage: "eurosign.circle.fill", target: 1, current: expenses.count),
            Milestone(id: "o10_fifty_spent", title: "Inversión cultural",
                      description: "Alcanza 50 € invertidos en tus libros.",
                      systemImage: "banknote.fill", target: 50, current: totalSpent),
        ]
    }
}

// MARK: - YearlyFigureProvider: su cifra para el resumen de un año (si el producto hace un resumen anual)

extension ExpensePlugin: YearlyFigureProvider {
    /// Lo gastado en los libros comprados ese año.
    func yearlyFigure(in year: Int, finishDate: (UUID) -> Date?, calendar: Calendar) -> YearlyFigure? {
        guard isEnabled else { return nil }
        return YearlyFigure(
            id: "gastos",
            label: "Gasto en libros",
            value: BookExpense.formatCurrency(totalSpent(in: year)),
            systemImage: "eurosign.circle"
        )
    }
}
#endif
