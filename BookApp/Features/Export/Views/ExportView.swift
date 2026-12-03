#if Exportacion
import SwiftUI

/// O9 Exportación: pantalla para exportar la biblioteca a CSV y/o Markdown (OR).
struct ExportView: View {
    let plugin: ExportPlugin
    let viewModel: BookListViewModel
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
        @Bindable var plugin = plugin
        return ZStack {
            Color.bookBackground(for: colorScheme).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("EXPORTACIÓN", systemImage: "square.and.arrow.up")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                        Text("Exportar Biblioteca")
                            .font(.system(size: 28, weight: .bold, design: .serif))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("CSV (\(ExportFormat.csv.filename))", isOn: $plugin.includeCSV)
                        Divider()
                        Toggle("Markdown (\(ExportFormat.markdown.filename))", isOn: $plugin.includeMarkdown)
                    }
                    .biblioCard(scheme: colorScheme)

                    Button(action: runExport) {
                        Label(buttonTitle, systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(plugin.canExport ? Color.bookAccent : Color.secondary.opacity(0.4)))
                    }
                    .buttonStyle(.plain)
                    .disabled(!plugin.canExport)

                    if let status = plugin.statusMessage {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(status).font(.subheadline.weight(.semibold))
                                .foregroundColor(plugin.isError ? .red : Color.bookAccentAdaptive(for: colorScheme))
                            ForEach(plugin.lastExportedURLs, id: \.self) { url in
                                Text(url.path).font(.caption).foregroundColor(.secondary).textSelection(.enabled)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .biblioCard(scheme: colorScheme)
                    }

                    if !plugin.lastPreview.isEmpty {
                        ScrollView(.horizontal) {
                            Text(plugin.lastPreview)
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                        }
                        .biblioCard(scheme: colorScheme)
                    }
                }
                .padding(20)
                .frame(maxWidth: 740)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
    }
#endif

    private var openUIBody: some View {
        @Bindable var plugin = plugin
        return Form {
            Section(header: Text("Formatos (elige al menos uno)")) {
                Toggle("CSV (\(ExportFormat.csv.filename))", isOn: $plugin.includeCSV)
                Toggle("Markdown (\(ExportFormat.markdown.filename))", isOn: $plugin.includeMarkdown)
            }
            Section(header: Text("Acción")) {
                Button(action: runExport) {
                    Label(buttonTitle, systemImage: "square.and.arrow.up")
                }
                .disabled(!plugin.canExport)
            }
            if let status = plugin.statusMessage {
                Section(header: Text("Resultado")) {
                    Text(status).foregroundColor(plugin.isError ? .red : Color.bookAccent)
                    ForEach(plugin.lastExportedURLs, id: \.self) { Text($0.path).bookCaption() }
                }
            }
            if !plugin.lastPreview.isEmpty {
                Section(header: Text("Vista previa")) {
                    Text(plugin.lastPreview).bookCaption()
                }
            }
        }
        .navigationTitle("Exportar")
    }

    private var buttonTitle: String {
        let n = viewModel.books.count
        return "Exportar \(n) \(n == 1 ? "libro" : "libros")"
    }

    private func runExport() {
        let categories = PluginRegistry.shared.plugin(ofType: CategoryPlugin.self)
        plugin.export(
            books: viewModel.books, progress: viewModel.progress, reviews: viewModel.reviews,
            categoriesForBook: { categories?.categories(for: $0).map(\.name) ?? [] }
        )
    }
}
#endif
