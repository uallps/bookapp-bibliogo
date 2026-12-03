#if Gastos
import Foundation

protocol ExpenseStorageProvider {
    func loadExpenses() async throws -> [BookExpense]
    func saveExpenses(_ expenses: [BookExpense]) async throws
}

/// Persiste los gastos en `expenses.json` dentro de Documentos.
final class JSONExpenseStorageProvider: ExpenseStorageProvider {
    private let fileURL: URL

    init(filename: String = "expenses.json") {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        fileURL = docs.appendingPathComponent(filename)
    }

    func loadExpenses() async throws -> [BookExpense] {
        try JSONDecoder().decode([BookExpense].self, from: Data(contentsOf: fileURL))
    }

    func saveExpenses(_ expenses: [BookExpense]) async throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(expenses).write(to: fileURL)
    }
}
#endif
