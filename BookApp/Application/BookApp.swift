import SwiftUI

@main
struct BookApp: App {
    /// Una sola configuración para toda la app: la comparten Biblioteca, Ajustes y los plugins.
    @State private var config: AppConfig
    @State private var viewModel: BookListViewModel
    @State private var selection: String? = "biblioteca"

    /// Los plugins se crean y se registran una sola vez, al arrancar la app.
    /// Es el único sitio del código que nombra cada plugin.
    init() {
        let config = AppConfig()
        // La biblioteca: los plugins que necesitan los libros (o cambiarlos) la reciben al crearse.
        let viewModel = BookListViewModel()
        // F3 Categorías: plugin común, se registra siempre (sin trait).
        PluginRegistry.shared.register(CategoryPlugin(config: config))
        // Las originales se registran aquí, cada una dentro de su trait:
#if Sugerencia
        // O1 Sugerencia de próxima lectura: propone el siguiente libro pendiente.
        PluginRegistry.shared.register(SuggestionPlugin(library: viewModel))
#endif
#if Logros
        // O2 Logros e insignias: solo aparecen los de las características incluidas en el producto.
        PluginRegistry.shared.register(AchievementPlugin(config: config, library: viewModel))
#endif
#if Autores
        // O5 Autores: fichas de autor y filtro por autor.
        PluginRegistry.shared.register(AuthorPlugin(config: config, library: viewModel))
#endif
#if Sagas
        // O6 Sagas y series: libros agrupados en orden y cuál toca leer después.
        PluginRegistry.shared.register(SagaPlugin(library: viewModel))
#endif
#if Portadas
        // O7 Foto de la portada: portadas personalizadas o buscadas en internet.
        PluginRegistry.shared.register(BookCoversPlugin())
#endif
#if ColaLectura
        // O8 Cola de lectura: orden de los próximos libros.
        PluginRegistry.shared.register(ReadingQueuePlugin(library: viewModel))
#endif
#if Exportacion
        // O9 Exportación: exportación a CSV y Markdown.
        PluginRegistry.shared.register(ExportPlugin(library: viewModel))
#endif
#if Gastos
        // O10 Gasto en libros: precio de cada libro y gasto por año.
        PluginRegistry.shared.register(ExpensePlugin(library: viewModel))
#endif
#if Importacion
        // O3 Importación: libros desde un CSV como el que genera la exportación.
        PluginRegistry.shared.register(ImportPlugin(library: viewModel))
#endif
#if ResumenAnual
        // O4 Resumen anual: libros terminados, páginas y lo más destacado de un año.
        PluginRegistry.shared.register(AnnualSummaryPlugin(library: viewModel))
#endif
        _config = State(wrappedValue: config)
        _viewModel = State(wrappedValue: viewModel)
    }

    var body: some Scene {
        WindowGroup {
#if os(iOS)
            TabView {
                BookListView(viewModel: viewModel)
                    .tabItem { Label("Biblioteca", systemImage: "books.vertical.fill") }
                NavigationStack {
                    StatisticsView(statistics: viewModel.statistics)
                }
                .tabItem { Label("Hábitos", systemImage: "leaf.fill") }
                // Las pantallas propias de los plugins activos.
                ForEach(PluginRegistry.shared.screens()) { screen in
                    NavigationStack {
                        screen.view
                    }
                    .tabItem { Label(screen.title, systemImage: screen.systemImage) }
                }
                NavigationStack {
                    SettingsView()
                }
                .tabItem { Label("Ajustes", systemImage: "slider.horizontal.3") }
            }
            .environment(config)
            .tint(Color.bookAccent)
#elseif os(macOS)
            NavigationSplitView {
                List(selection: $selection) {
                    Section {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.bookAccent)
                                    .frame(width: 30, height: 30)
                                Image(systemName: "book.pages.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text("BiblioGo")
                                    .font(.system(.headline, design: .serif))
                                Text("Espacio sereno")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    Section("Explorar") {
                        NavigationLink(value: "biblioteca") {
                            Label("Biblioteca", systemImage: "books.vertical.fill")
                        }
                        NavigationLink(value: "estadisticas") {
                            Label("Hábitos", systemImage: "leaf.fill")
                        }
                        // Las pantallas propias de los plugins activos.
                        ForEach(PluginRegistry.shared.screens()) { screen in
                            NavigationLink(value: screen.tag) {
                                Label(screen.title, systemImage: screen.systemImage)
                            }
                        }
                        NavigationLink(value: "ajustes") {
                            Label("Ajustes", systemImage: "slider.horizontal.3")
                        }
                    }
                }
                .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 270)
            } detail: {
                switch selection {
                case "biblioteca":
                    BookListView(viewModel: viewModel)
                case "estadisticas":
                    NavigationStack {
                        StatisticsView(statistics: viewModel.statistics)
                    }
                case "ajustes":
                    NavigationStack {
                        SettingsView()
                    }
                default:
                    if let screen = PluginRegistry.shared.screen(tag: selection) {
                        NavigationStack {
                            screen.view
                        }
                    } else {
                        BookListView(viewModel: viewModel)
                    }
                }
            }
            .environment(config)
            .tint(Color.bookAccent)
#else
            NavigationSplitView {
                List(selection: $selection) {
                    NavigationLink(value: "biblioteca") {
                        Label("Biblioteca", systemImage: "books.vertical")
                    }
                    NavigationLink(value: "estadisticas") {
                        Label("Estadísticas", systemImage: "checklist")
                    }
                    // Las pantallas propias de los plugins activos.
                    ForEach(PluginRegistry.shared.screens()) { screen in
                        NavigationLink(value: screen.tag) {
                            Label(screen.title, systemImage: screen.systemImage)
                        }
                    }
                    NavigationLink(value: "ajustes") {
                        Label("Ajustes", systemImage: "gearshape")
                    }
                }
            } detail: {
                switch selection {
                case "biblioteca":
                    BookListView(viewModel: viewModel)
                case "estadisticas":
                    NavigationStack {
                        StatisticsView(statistics: viewModel.statistics)
                    }
                case "ajustes":
                    SettingsView()
                default:
                    if let screen = PluginRegistry.shared.screen(tag: selection) {
                        NavigationStack {
                            screen.view
                        }
                    } else {
                        Text("Elige una opción")
                    }
                }
            }
            .environment(config)
#endif
        }
#if os(macOS)
        .defaultSize(width: 1060, height: 740)
#endif
    }
}
