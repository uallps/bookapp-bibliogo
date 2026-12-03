import SwiftUI

@main
struct BookApp: App {
    /// Una sola configuración para toda la app: la comparten Biblioteca y Ajustes.
    @State private var config = AppConfig()
    @State private var viewModel = BookListViewModel()
    @State private var selection: String? = "biblioteca"
    /// F3 Categorías: plugin común, se crea y se registra siempre (sin trait).
    @State private var categories: CategoryPlugin

    /// Los plugins se crean y se registran una sola vez, al arrancar la app.
    init() {
        let categories = CategoryPlugin()
        PluginRegistry.shared.register(categories)
        _categories = State(wrappedValue: categories)
#if Exportacion
        PluginRegistry.shared.register(ExportPlugin())
#endif
#if Gastos
        PluginRegistry.shared.register(ExpensePlugin())
#endif
    }

    private var navPlugins: [NavigationPlugin] {
        PluginRegistry.shared.navigationPlugins
    }

    var body: some Scene {
        WindowGroup {
            rootContent
                .environment(config)
                .environment(categories)
        }
#if os(macOS)
        .defaultSize(width: 1060, height: 740)
#endif
    }

    @ViewBuilder
    private var rootContent: some View {
#if os(iOS)
        TabView {
            BookListView(viewModel: viewModel)
                .tabItem { Label("Biblioteca", systemImage: "books.vertical.fill") }
            NavigationStack {
                StatisticsView(statistics: viewModel.statistics)
            }
            .tabItem { Label("Hábitos", systemImage: "leaf.fill") }
            ForEach(Array(navPlugins.enumerated()), id: \.offset) { _, plugin in
                NavigationStack {
                    plugin.makeDestination(viewModel: viewModel)
                }
                .tabItem { Label(plugin.title, systemImage: plugin.appleIcon) }
            }
            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Ajustes", systemImage: "slider.horizontal.3") }
        }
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
                    ForEach(Array(navPlugins.enumerated()), id: \.offset) { _, plugin in
                        NavigationLink(value: plugin.navigationID) {
                            Label(plugin.title, systemImage: plugin.appleIcon)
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
                if let plugin = navPlugins.first(where: { $0.navigationID == selection }) {
                    NavigationStack {
                        plugin.makeDestination(viewModel: viewModel)
                    }
                } else {
                    BookListView(viewModel: viewModel)
                }
            }
        }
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
                ForEach(Array(navPlugins.enumerated()), id: \.offset) { _, plugin in
                    NavigationLink(value: plugin.navigationID) {
                        Label(plugin.title, systemImage: plugin.openUIIcon)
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
                if let plugin = navPlugins.first(where: { $0.navigationID == selection }) {
                    NavigationStack {
                        plugin.makeDestination(viewModel: viewModel)
                    }
                } else {
                    Text("Elige una opción")
                }
            }
        }
#endif
    }
}
