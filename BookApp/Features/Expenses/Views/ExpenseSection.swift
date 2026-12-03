#if Gastos
import SwiftUI

/// O10 Gasto en libros: sección del detalle para editar precio y año de compra.
struct ExpenseSection: View {
    let bookID: UUID
    @Binding var expense: BookExpense?

    @State private var priceText = ""
    @State private var year = BookExpense.currentYear
#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
        Group {
#if !canImport(SwiftOpenUI)
            appleCard
#else
            openUISection
#endif
        }
        .onAppear { sync() }
    }

#if !canImport(SwiftOpenUI)
    private var appleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Gasto en el libro", systemImage: "eurosign.circle")
                    .font(.caption.weight(.bold))
                    .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                Spacer()
                if let expense {
                    Text(BookExpense.formatCurrency(expense.price))
                        .font(.caption.weight(.bold))
                        .foregroundColor(Color.bookSageForeground(for: colorScheme))
                }
            }
            HStack(spacing: 12) {
                TextField("Precio (€)", text: $priceText)
                    .textFieldStyle(.plain)
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.bookBackground(for: colorScheme)))
                    .onChange(of: priceText) { _, _ in applyPrice() }
                Stepper("Año " + String(year), value: yearBinding, in: 1950...2100)
            }
            if expense != nil {
                Button("Quitar precio", role: .destructive, action: clear)
                    .font(.caption.weight(.semibold))
            }
        }
        .biblioCard(scheme: colorScheme)
    }
#endif

    private var openUISection: some View {
        Section(header: Text("Gasto en el libro")) {
            TextField("Precio (€)", text: $priceText)
            Stepper("Año de compra: " + String(year), value: yearBinding, in: 1950...2100)
            HStack(spacing: 12) {
                Button("Guardar precio", action: applyPrice)
                if expense != nil { Button("Quitar precio", action: clear) }
            }
            if let expense {
                Text("Guardado: " + BookExpense.formatCurrency(expense.price) + " (" + String(expense.purchaseYear) + ")")
                    .bookCaption()
            }
        }
    }

    private var yearBinding: Binding<Int> {
        Binding(get: { year }, set: { newYear in
            year = newYear
            if let current = expense { expense = BookExpense(bookID: bookID, price: current.price, purchaseYear: newYear) }
        })
    }

    private func sync() {
        priceText = expense.map { String(format: "%.2f", $0.price) } ?? ""
        year = expense?.purchaseYear ?? BookExpense.currentYear
    }

    private func applyPrice() {
        let normalized = priceText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        if normalized.isEmpty {
            expense = nil
        } else if let value = Double(normalized), value >= 0 {
            expense = BookExpense(bookID: bookID, price: value, purchaseYear: year)
        }
    }

    private func clear() {
        priceText = ""
        year = BookExpense.currentYear
        expense = nil
    }
}
#endif
