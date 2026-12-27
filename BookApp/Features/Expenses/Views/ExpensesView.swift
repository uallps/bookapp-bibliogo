#if Gastos
import SwiftUI

/// O10 Gasto en libros: precio de cada libro, gasto total, gasto medio y gasto por año.
struct ExpensesView: View {
    let plugin: ExpensePlugin
#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        appleBody
#else
        openUIBody
#endif
    }

#if !canImport(SwiftOpenUI)
    private var appleBody: some View {
        let summaries = plugin.yearlySummaries
        let maxAmount = summaries.map(\.totalAmount).max() ?? 1
        return ZStack {
            Color.bookBackground(for: colorScheme).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("GASTO EN LIBROS", systemImage: "eurosign.circle.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                        Text("Gastos de tu Biblioteca")
                            .font(.system(size: 28, weight: .bold, design: .serif))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("PRECIO POR LIBRO").font(.caption2.weight(.bold)).foregroundColor(.secondary)
                        if plugin.books.isEmpty {
                            Text("No hay libros en la biblioteca.").font(.subheadline).foregroundColor(.secondary)
                        } else {
                            ForEach(plugin.books) { book in
                                let exp = plugin.expense(for: book.id)
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(book.title.isEmpty ? "Sin título" : book.title).font(.subheadline.weight(.semibold))
                                        if let exp {
                                            Text("Año " + String(exp.purchaseYear)).font(.caption).foregroundColor(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Text(exp.map { BookExpense.formatCurrency($0.price) } ?? "Sin precio")
                                        .font(.subheadline.weight(exp == nil ? .regular : .bold))
                                        .foregroundColor(exp == nil ? .secondary : Color.bookAccentAdaptive(for: colorScheme))
                                }
                            }
                        }
                    }
                    .biblioCard(scheme: colorScheme)

                    HStack(spacing: 12) {
                        metric("Gasto total", BookExpense.formatCurrency(plugin.totalSpent))
                        metric("Gasto medio", BookExpense.formatCurrency(plugin.averagePrice))
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("GASTO POR AÑO").font(.caption2.weight(.bold)).foregroundColor(.secondary)
                        if summaries.isEmpty {
                            Text("Abre cualquier libro para añadir su precio y año de compra.").font(.subheadline).foregroundColor(.secondary)
                        } else {
                            ForEach(summaries) { s in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Label(String(s.year), systemImage: "calendar").font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text("\(s.bookCount) \(s.bookCount == 1 ? "libro" : "libros")").font(.caption).foregroundColor(.secondary)
                                        Text(BookExpense.formatCurrency(s.totalAmount)).font(.subheadline.weight(.bold))
                                    }
                                    BiblioProgressBar(progress: maxAmount > 0 ? s.totalAmount / maxAmount : 0, color: Color.bookAccentAdaptive(for: colorScheme))
                                }
                            }
                        }
                    }
                    .biblioCard(scheme: colorScheme)
                }
                .padding(20)
                .frame(maxWidth: 740)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(.title3, design: .serif).bold())
            Text(title).font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .biblioCard(scheme: colorScheme, padding: 14)
    }
#endif

    private var openUIBody: some View {
        Form {
            Section(header: Text("Precio por libro")) {
                if plugin.books.isEmpty {
                    Text("No hay libros en la biblioteca.").bookCaption()
                } else {
                    ForEach(plugin.books) { book in
                        let exp = plugin.expense(for: book.id)
                        HStack {
                            Text(exp.map { "\(book.title) (\($0.purchaseYear))" } ?? book.title)
                            Spacer()
                            if let exp {
                                Text(BookExpense.formatCurrency(exp.price)).bold()
                            } else {
                                Text("Sin precio").bookCaption()
                            }
                        }
                    }
                }
            }
            Section(header: Text("Resumen de gastos")) {
                HStack { Label("Gasto total", systemImage: "tag"); Spacer(); Text(BookExpense.formatCurrency(plugin.totalSpent)).bold() }
                HStack { Label("Gasto medio", systemImage: "info.circle"); Spacer(); Text(BookExpense.formatCurrency(plugin.averagePrice)).bold() }
            }
            Section(header: Text("Gasto por año")) {
                if plugin.yearlySummaries.isEmpty {
                    Text("Abre un libro para añadir su precio y año de compra.").bookCaption()
                } else {
                    ForEach(plugin.yearlySummaries) { s in
                        HStack {
                            Label(String(s.year), systemImage: "calendar")
                            Spacer()
                            Text("\(s.bookCount) \(s.bookCount == 1 ? "libro" : "libros")").bookCaption()
                            Text(BookExpense.formatCurrency(s.totalAmount)).bold()
                        }
                    }
                }
            }
        }
        .navigationTitle("Gastos")
    }
}
#endif
