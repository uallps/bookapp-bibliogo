import SwiftUI

@main
struct BookApp: App {
    /// Una sola configuración para toda la app: la comparten Biblioteca, Ajustes y los plugins.
    @State private var config: AppConfig
    @State private var viewModel: BookListViewModel
    @State private var selection: String? = "biblioteca"

    /// Los plugins los crea el registro una sola vez, al arrancar la app. La app no nombra
    /// ninguno: le pasa al registro el manifiesto del producto (PluginManifest).
    /// Un producto mal configurado (un plugin sin los que requiere) no arranca.
    init() {
        let config = AppConfig()
        // La biblioteca: los plugins que necesitan los libros (o cambiarlos) la reciben en su contexto.
        // Los libros se guardan en el almacenamiento elegido en Ajustes (XOR: JSON o SwiftData).
        let viewModel = BookListViewModel(storageProvider: config.storageType.makeProvider())
        do {
            try PluginRegistry.shared.load(PluginManifest.plugins, config: config, library: viewModel)
        } catch {
            fatalError("Producto no válido: \(error)")
        }
        _config = State(wrappedValue: config)
        _viewModel = State(wrappedValue: viewModel)
    }

    var body: some Scene {
        WindowGroup {
#if os(iOS)
            TabView {
                BookListView(viewModel: viewModel)
                    .tabItem { Label("Biblioteca", systemImage: "books.vertical.fill") }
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
            .environment(viewModel)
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
            .environment(viewModel)
            .tint(Color.bookAccent)
#else
            NavigationSplitView {
                List(selection: $selection) {
                    NavigationLink(value: "biblioteca") {
                        Label("Biblioteca", systemImage: "books.vertical")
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
            .environment(viewModel)
#endif
        }
#if os(macOS)
        .defaultSize(width: 1060, height: 740)
#endif
    }
}
