import SwiftUI

/// Plugin que aporta una pantalla principal a la navegación (barra lateral o pestaña).
protocol NavigationPlugin: FeaturePlugin {
    /// Identificador único de la sección en la navegación.
    var navigationID: String { get }
    /// Título visible en la barra lateral o pestaña.
    var title: String { get }
    /// Icono SF Symbol para macOS e iOS.
    var appleIcon: String { get }
    /// Icono compatible con SwiftOpenUI (Linux y Windows).
    var openUIIcon: String { get }
    /// Vista destino de la sección.
    @MainActor func makeDestination(viewModel: BookListViewModel) -> AnyView
}

/// Plugin que aporta una sección propia en la pantalla de detalle de un libro.
protocol BookDetailPlugin: FeaturePlugin {
    @MainActor func makeDetailSection(for book: Book) -> AnyView
}

/// Plugin que aporta una etiqueta o insignia opcional en cada fila de la biblioteca.
protocol BookRowPlugin: FeaturePlugin {
    @MainActor func rowBadgeText(for book: Book) -> String?
}
