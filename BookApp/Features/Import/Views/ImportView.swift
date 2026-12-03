#if Importacion
import SwiftUI
#if !canImport(SwiftOpenUI)
import UniformTypeIdentifiers
#endif

/// O3 Importación: pantalla para leer un CSV, revisar la vista previa e importar.
/// Recibe el plugin (no lo busca en el entorno) y solo dibuja lo que este prepara.
struct ImportView: View {
    let plugin: ImportPlugin

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingImporter = false
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        appleBody
#else
        openUIBody
#endif
    }

    // MARK: - Textos (como String, para que los números se vean igual en todas las plataformas)

    private func summaryText(_ preview: ImportPreview) -> String {
        var parts = [plugin.booksText(preview.newBooks.count) + " nuevos"]
        if !preview.duplicates.isEmpty {
            parts.append(String(preview.duplicates.count) + " ya en tu biblioteca")
        }
        if !preview.issues.isEmpty {
            parts.append(preview.issues.count == 1 ? "1 aviso" : String(preview.issues.count) + " avisos")
        }
        return parts.joined(separator: " · ")
    }

    private func importButtonTitle(_ preview: ImportPreview) -> String {
        "Importar " + plugin.booksText(preview.newBooks.count)
    }

    private func detailText(_ candidate: ImportCandidate) -> String {
        var parts = [candidate.author ?? "Sin autor", candidate.status.rawValue]
        if let total = candidate.totalPages {
            parts.append(String(candidate.currentPage ?? 0) + "/" + String(total) + " págs.")
        }
        if !candidate.categories.isEmpty {
            parts.append(candidate.categories.joined(separator: ", "))
        }
        return parts.joined(separator: " · ")
    }

    private func issueText(_ issue: ImportIssue) -> String {
        "Fila " + String(issue.line) + ": " + issue.message
    }

    private var helpText: String {
        "Lee un CSV como el que genera Exportar (" + LibraryImporter.defaultFilename
            + "). Antes de añadir nada verás qué libros se importan; los que ya tienes se omiten."
    }

#if !canImport(SwiftOpenUI)
    // MARK: - Apple

    private var appleBody: some View {
        ZStack {
            Color.bookBackground(for: colorScheme).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("IMPORTACIÓN", systemImage: "square.and.arrow.down")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                        Text("Importar libros")
                            .font(.system(size: 28, weight: .bold, design: .serif))
                        Text(verbatim: helpText)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 10) {
                        appleActionButton(
                            title: "Leer la última exportación",
                            systemImage: "doc.text",
                            prominent: true,
                            action: plugin.loadPreviewFromExport
                        )
                        appleActionButton(
                            title: "Elegir archivo…",
                            systemImage: "folder",
                            prominent: false,
                            action: { showingImporter = true }
                        )
                    }

                    if let status = plugin.statusMessage {
                        Text(verbatim: status)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(plugin.isError ? .red : Color.bookAccentAdaptive(for: colorScheme))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .biblioCard(scheme: colorScheme)
                    }

                    if let preview = plugin.preview {
                        applePreview(preview)
                    }
                }
                .padding(20)
                .frame(maxWidth: 740)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                // El Mac solo deja leer el fichero elegido mientras dura este acceso.
                let accessed = url.startAccessingSecurityScopedResource()
                defer {
                    if accessed { url.stopAccessingSecurityScopedResource() }
                }
                plugin.loadPreview(from: url)
            case .failure(let error):
                print("No se ha podido elegir el fichero: \(error)")
            }
        }
    }

    private func appleActionButton(
        title: String,
        systemImage: String,
        prominent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(prominent ? .white : Color.bookAccentAdaptive(for: colorScheme))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(prominent ? Color.bookAccent : Color.bookSageSurface(for: colorScheme))
                )
        }
        .buttonStyle(.plain)
    }

    private func applePreview(_ preview: ImportPreview) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("VISTA PREVIA")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.secondary)
                    Text(verbatim: plugin.previewFileName)
                        .font(.system(.headline, design: .serif))
                }
                Spacer()
                Text(verbatim: summaryText(preview))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            ForEach(preview.newBooks) { candidate in
                appleCandidateRow(candidate, dimmed: false)
            }

            if !preview.duplicates.isEmpty {
                Divider()
                Text("YA EN TU BIBLIOTECA (SE OMITEN)")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.secondary)
                ForEach(preview.duplicates) { candidate in
                    appleCandidateRow(candidate, dimmed: true)
                }
            }

            if !preview.issues.isEmpty {
                Divider()
                ForEach(preview.issues) { issue in
                    Label {
                        Text(verbatim: issueText(issue))
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                    }
                }
            }

            HStack(spacing: 10) {
                Button("Cancelar", action: plugin.cancelPreview)
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: plugin.importPreview) {
                    Label(importButtonTitle(preview), systemImage: "tray.and.arrow.down.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(preview.newBooks.isEmpty ? Color.secondary.opacity(0.4) : Color.bookAccent)
                        )
                }
                .buttonStyle(.plain)
                .disabled(preview.newBooks.isEmpty)
            }
        }
        .biblioCard(scheme: colorScheme)
    }

    private func appleCandidateRow(_ candidate: ImportCandidate, dimmed: Bool) -> some View {
        HStack(spacing: 12) {
            BookCoverView(title: candidate.title, author: candidate.author, width: 30, height: 43)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: candidate.title)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                Text(verbatim: detailText(candidate))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if let rating = candidate.rating {
                Label(String(format: "%.1f", rating), systemImage: "star.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.bookStar)
            }
        }
        .opacity(dimmed ? 0.45 : 1)
    }
#endif

    // MARK: - Linux y Windows

    private var openUIBody: some View {
        @Bindable var plugin = plugin
        return Form {
            Section(header: Text("Archivo")) {
                Text(helpText)
                    .bookCaption()
                TextField("Ruta del CSV", text: $plugin.filePath)
                HStack(spacing: 12) {
                    Button("Leer archivo") {
                        plugin.loadPreviewFromPath()
                    }
                    Button("Leer la última exportación") {
                        plugin.loadPreviewFromExport()
                    }
                }
            }

            if let status = plugin.statusMessage {
                Section(header: Text("Resultado")) {
                    Text(status)
                        .foregroundColor(plugin.isError ? .red : Color.bookAccent)
                }
            }

            if let preview = plugin.preview {
                Section(header: Text("Vista previa: " + plugin.previewFileName)) {
                    Text(summaryText(preview))
                        .bookCaption()
                    ForEach(preview.newBooks) { candidate in
                        VStack(alignment: .leading) {
                            Text(candidate.title)
                            Text(detailText(candidate))
                                .bookCaption()
                        }
                    }
                    HStack(spacing: 12) {
                        Button(importButtonTitle(preview)) {
                            plugin.importPreview()
                        }
                        Button("Cancelar") {
                            plugin.cancelPreview()
                        }
                    }
                }

                if !preview.duplicates.isEmpty {
                    Section(header: Text("Ya en tu biblioteca (se omiten)")) {
                        ForEach(preview.duplicates) { candidate in
                            Text(candidate.title)
                                .bookCaption()
                        }
                    }
                }

                if !preview.issues.isEmpty {
                    Section(header: Text("Avisos")) {
                        ForEach(preview.issues) { issue in
                            Text(issueText(issue))
                                .bookCaption()
                        }
                    }
                }
            }
        }
        .navigationTitle("Importar")
    }
}
#endif
