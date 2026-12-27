#if Gastos
import Foundation

/// O10 Gasto en libros: precio de compra y año asociados a un libro por `bookID`.
struct BookExpense: Identifiable, Codable, Equatable {
    var id: UUID { bookID }
    var bookID: UUID
    var price: Double
    var purchaseYear: Int

    init(bookID: UUID, price: Double, purchaseYear: Int = BookExpense.currentYear) {
        self.bookID = bookID
        self.price = max(0, price)
        self.purchaseYear = purchaseYear
    }

    static var currentYear: Int { Calendar.current.component(.year, from: Date()) }
    static func formatCurrency(_ amount: Double) -> String {
        String(format: "%.2f €", amount).replacingOccurrences(of: ".", with: ",")
    }
}

/// Resumen del gasto acumulado en un año concreto.
struct YearlyExpenseSummary: Identifiable, Equatable {
    var id: Int { year }
    let year: Int
    let totalAmount: Double
    let bookCount: Int
}
#endif
