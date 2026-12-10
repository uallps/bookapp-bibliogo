import SwiftUI

/// Pantalla de Ajustes: activa o desactiva las características en ejecución.
/// Debajo de los ajustes del núcleo van los de los plugins, sin saber de quién son.
struct SettingsView: View {
    @Environment(AppConfig.self) private var config

#if !canImport(SwiftOpenUI)
    @Environment(\.colorScheme) private var colorScheme
    /// La biblioteca, para cambiar dónde se guardan los libros (XOR de persistencia).
    @Environment(BookListViewModel.self) private var library
#endif

    var body: some View {
#if !canImport(SwiftOpenUI)
        appleSettingsBody
#else
        openUISettingsBody
#endif
    }

#if !canImport(SwiftOpenUI)
    private var appleSettingsBody: some View {
        @Bindable var config = config
        return ZStack {
            Color.bookBackground(for: colorScheme)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.caption2)
                                .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                            Text("PREFERENCIAS")
                                .font(.caption2.weight(.bold))
                                .tracking(1.3)
                                .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
                        }

                        Text("Ajustes")
                            .font(.system(size: 30, weight: .bold, design: .serif))
                            .foregroundColor(.primary)

                        Text("Personaliza qué detalles aparecen en tu biblioteca.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    VStack(spacing: 0) {
                        FeatureToggle(
                            title: "Mostrar autores",
                            subtitle: "Ver el nombre del autor debajo del título",
                            systemImage: "person.text.rectangle",
                            isOn: $config.showAuthors
                        )

                        // Los ajustes de los plugins, también de los apagados.
                        ForEach(PluginRegistry.shared.settingsViews()) { pluginView in
                            Divider().padding(.leading, 48)
                            pluginView.view
                        }
                    }
                    .biblioCard(scheme: colorScheme, cornerRadius: 18, padding: 16)

                    storageCard

                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.bookAccent)
                                .frame(width: 38, height: 38)
                            Image(systemName: "book.pages.fill")
                                .font(.subheadline)
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("BiblioGo")
                                .font(.system(.subheadline, design: .serif).bold())
                            Text("Tu espacio de lectura consciente")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .biblioCard(scheme: colorScheme, cornerRadius: 16, padding: 14)
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 18)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
    }

    private var horizontalPadding: CGFloat {
#if os(macOS)
        return 28
#else
        return 18
#endif
    }

    /// Persistencia (XOR): dónde se guardan los libros. Solo en Apple hay dónde elegir;
    /// en Linux y Windows los libros van siempre en JSON. Al cambiar, la biblioteca carga
    /// los libros de ese almacenamiento.
    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Almacenamiento", systemImage: "externaldrive")
                .font(.caption.weight(.bold))
                .foregroundColor(Color.bookAccentAdaptive(for: colorScheme))
            Picker("Guardar los libros en", selection: Binding(
                get: { config.storageType },
                set: { type in
                    config.storageType = type
                    let library = library
                    Task { await library.useStorage(type.makeProvider()) }
                }
            )) {
                ForEach(StorageType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .pickerStyle(.segmented)
            Text("Cada almacenamiento guarda sus propios libros. Las notas, el progreso y los demás datos de las características van siempre en JSON.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .biblioCard(scheme: colorScheme, cornerRadius: 18, padding: 16)
    }

#endif

    private var openUISettingsBody: some View {
        @Bindable var config = config
        return Form {
            Section(header: Text("Características")) {
                Toggle("Mostrar autores", isOn: $config.showAuthors)
                // Los ajustes de los plugins, también de los apagados.
                ForEach(PluginRegistry.shared.settingsViews()) { pluginView in
                    pluginView.view
                }
            }
        }
        .navigationTitle("Ajustes")
    }
}
