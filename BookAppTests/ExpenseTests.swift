#if Gastos
import Foundation
import Testing
@testable import BookApp

/// Espía del almacenamiento de gastos (O10): devuelve lo que le digamos y apunta cada guardado.
final class SpyExpenseStorageProvider: ExpenseStorageProvider {
    var expensesToLoad: [BookExpense]
    private(set) var savedLists: [[BookExpense]] = []

    init(expensesToLoad: [BookExpense] = []) {
        self.expensesToLoad = expensesToLoad
    }

    func loadExpenses() async throws -> [BookExpense] {
        expensesToLoad
    }

    func saveExpenses(_ expenses: [BookExpense]) async throws {
        savedLists.append(expenses)
    }
}

/// O10 Gastos: el modelo BookExpense. Lógica pura: precios y formato de moneda.
@Suite("Gastos: BookExpense")
struct BookExpenseTests {

    @Test("Un precio negativo se corrige a cero y el id coincide con bookID")
    func clampsNegativePrice() {
        let bookID = UUID()
        let expense = BookExpense(bookID: bookID, price: -12.5, purchaseYear: 2026)

        #expect(expense.id == bookID)
        #expect(expense.price == 0)
        #expect(expense.purchaseYear == 2026)
    }

    @Test("Formatea importes en euros con coma decimal",
          arguments: [(0.0, "0,00 €"), (12.5, "12,50 €"), (19.95, "19,95 €")])
    func formatsCurrency(amount: Double, expected: String) {
        #expect(BookExpense.formatCurrency(amount) == expected)
    }
}

/// O10 Gastos: el plugin. Carga y guarda gastos, calcula totales y resúmenes anuales,
/// y limpia el gasto cuando el núcleo borra un libro.
@Suite("Plugin: ExpensePlugin (O10)", .serialized)
final class ExpensePluginTests {
    static let suiteName = "BookAppTests.ExpensePlugin"
    let defaults: UserDefaults

    init() {
        defaults = makeDefaults(Self.suiteName)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    /// Crea la biblioteca con un espía y registra el plugin de gastos en su registro.
    func makePlugin(books: [Book] = [], storage: SpyExpenseStorageProvider = SpyExpenseStorageProvider())
        async -> (ExpensePlugin, BookListViewModel, PluginRegistry) {
        let registry = PluginRegistry()
        let library = await makeViewModel(storage: SpyStorageProvider(booksToLoad: books), registry: registry)
        let plugin = ExpensePlugin(library: library, storageProvider: storage, defaults: defaults)
        await plugin.loadExpenses()
        registry.register(plugin)
        return (plugin, library, registry)
    }

    @Test("Carga los gastos guardados")
    func loadsSavedExpenses() async {
        let book = Book(title: "Dune")
        let saved = BookExpense(bookID: book.id, price: 22.90, purchaseYear: 2025)
        let storage = SpyExpenseStorageProvider(expensesToLoad: [saved])

        let (plugin, _, _) = await makePlugin(books: [book], storage: storage)

        #expect(plugin.expense(for: book.id) == saved)
        #expect(plugin.totalSpent == 22.90)
    }

    @Test("Añadir, actualizar y borrar un gasto; cada cambio se guarda")
    func setUpdateAndRemoveExpenseSaves() async {
        let book = Book(title: "Dune")
        let storage = SpyExpenseStorageProvider()
        let (plugin, _, _) = await makePlugin(books: [book], storage: storage)

        let first = BookExpense(bookID: book.id, price: 15.0, purchaseYear: 2025)
        plugin.setExpense(first)
        await plugin.lastSave?.value
        #expect(plugin.expense(for: book.id) == first)
        #expect(storage.savedLists.last == [first])

        // Actualizar el mismo libro reemplaza el gasto en vez de duplicarlo.
        let updated = BookExpense(bookID: book.id, price: 18.5, purchaseYear: 2026)
        plugin.setExpense(updated)
        await plugin.lastSave?.value
        #expect(plugin.expenses == [updated])
        #expect(storage.savedLists.last == [updated])

        plugin.removeExpense(for: book.id)
        await plugin.lastSave?.value
        #expect(plugin.expense(for: book.id) == nil)
        #expect(storage.savedLists.last == [])
    }

    @Test("Calcula el total, el precio medio y el resumen por años (del más reciente al más antiguo)")
    func totalsAndYearlySummaries() async {
        let a = Book(title: "A")
        let b = Book(title: "B")
        let c = Book(title: "C")
        let (plugin, _, _) = await makePlugin(books: [a, b, c])

        // Sin gastos: todo a cero.
        #expect(plugin.totalSpent == 0)
        #expect(plugin.averagePrice == 0)
        #expect(plugin.yearlySummaries.isEmpty)

        plugin.setExpense(BookExpense(bookID: a.id, price: 10, purchaseYear: 2024))
        plugin.setExpense(BookExpense(bookID: b.id, price: 20, purchaseYear: 2026))
        plugin.setExpense(BookExpense(bookID: c.id, price: 30, purchaseYear: 2026))

        #expect(plugin.totalSpent == 60)
        #expect(plugin.averagePrice == 20)
        #expect(plugin.totalSpent(in: 2026) == 50)
        #expect(plugin.totalSpent(in: 2024) == 10)
        #expect(plugin.totalSpent(in: 2020) == 0)
        #expect(plugin.yearlySummaries == [
            YearlyExpenseSummary(year: 2026, totalAmount: 50, bookCount: 2),
            YearlyExpenseSummary(year: 2024, totalAmount: 10, bookCount: 1),
        ])
    }

    @Test("Al borrar un libro en la biblioteca, el núcleo avisa y se borra solo su gasto")
    func deletingBookRemovesItsExpense() async {
        let kept = Book(title: "Se queda")
        let removed = Book(title: "Se borra")
        let storage = SpyExpenseStorageProvider()
        let (plugin, library, _) = await makePlugin(books: [kept, removed], storage: storage)
        let keptExpense = BookExpense(bookID: kept.id, price: 14.0, purchaseYear: 2026)
        plugin.setExpense(keptExpense)
        plugin.setExpense(BookExpense(bookID: removed.id, price: 21.0, purchaseYear: 2026))

        library.removeBook(id: removed.id)
        await plugin.lastSave?.value

        #expect(plugin.expenses == [keptExpense])
        #expect(storage.savedLists.last == [keptExpense])
    }

    @Test("Cambiar el estado de un libro en la biblioteca conserva su gasto")
    func statusChangeKeepsExpense() async {
        let book = Book(title: "Dune", status: .pendiente)
        let (plugin, library, _) = await makePlugin(books: [book])
        let expense = BookExpense(bookID: book.id, price: 19.95, purchaseYear: 2026)
        plugin.setExpense(expense)

        library.advanceStatus(id: book.id)      // Pendiente → Leyendo
        library.advanceStatus(id: book.id)      // Leyendo → Terminado

        #expect(plugin.expense(for: book.id) == expense)
    }

    @Test("El ajuste «Mostrar gastos» se guarda y quita la pantalla de la barra lateral")
    func settingHidesScreen() async {
        let (plugin, _, registry) = await makePlugin()
        #expect(plugin.isEnabled)
        #expect(plugin.screenTitle == "Gastos")
        #expect(registry.screens().map(\.title) == ["Gastos"])

        plugin.showExpenses = false

        #expect(!plugin.isEnabled)
        #expect(defaults.object(forKey: "showExpenses") as? Bool == false)
        #expect(registry.screens().isEmpty)
    }
}
#endif
