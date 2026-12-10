// swift-tools-version: 6.2
// Paquete para Linux y Windows. Compila la MISMA carpeta BookApp/ que usa Xcode
// (en Mac se abre BookApp.xcodeproj y se usa el SwiftUI de Apple).
import PackageDescription

#if os(Linux)
let backend: Target.Dependency = .product(name: "BackendGTK4", package: "SwiftOpenUI")
#elseif os(Windows)
let backend: Target.Dependency = .product(name: "BackendWin32", package: "SwiftOpenUI")
#else
let backend: Target.Dependency? = nil
#endif

// Mismos ajustes de Swift que el proyecto de Xcode, para la app y para sus pruebas.
let swiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v5),
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "BookApp",
    // Características y productos de la línea: cada trait activo es una variable de
    // compilación (#if Sagas...). F1–F5 forman parte de todos los productos; las originales
    // O1–O10 son opcionales. En Xcode, cada producto es un target con su esquema compartido.
    traits: [
        .trait(name: "Sugerencia",          description: "O1: sugerencia de próxima lectura"),
        .trait(name: "SugerenciaAleatoria", description: "O1a: sugerencia aleatoria (XOR con tiempo y extensión)", enabledTraits: ["Sugerencia"]),
        .trait(name: "Logros",       description: "O2: logros e insignias"),
        .trait(name: "Importacion",  description: "O3: importación de libros desde CSV"),
        .trait(name: "ResumenAnual", description: "O4: resumen del año lector"),
        .trait(name: "Autores",      description: "O5: fichas de autor y filtro por autor"),
        .trait(name: "Sagas",        description: "O6: sagas y series"),
        .trait(name: "Portadas",     description: "O7: foto de la portada"),
        .trait(name: "ColaLectura",  description: "O8: cola de lectura"),
        .trait(name: "Exportacion",  description: "O9: exportación a CSV y Markdown"),
        .trait(name: "Gastos",       description: "O10: gasto en libros"),

        // Productos de la línea (sesión 9): un producto es una selección de características.
        // Todos llevan el núcleo común (F1–F5); cada miembro del equipo tiene el suyo con
        // sus dos originales, y Completa las lleva todas. Sin traits, el producto base.
        .trait(name: "Lector",        description: "Producto de Sergio: sugerencia y logros",
               enabledTraits: ["Sugerencia", "Logros"]),
        .trait(name: "Balance",       description: "Producto de Hugo: importación y resumen anual",
               enabledTraits: ["Importacion", "ResumenAnual"]),
        .trait(name: "Coleccionista", description: "Producto de Arturo: autores y sagas",
               enabledTraits: ["Autores", "Sagas"]),
        .trait(name: "Vitrina",       description: "Producto de Javier: portadas y cola de lectura",
               enabledTraits: ["Portadas", "ColaLectura"]),
        .trait(name: "Gestor",        description: "Producto de Iván: exportación y gastos",
               enabledTraits: ["Exportacion", "Gastos"]),
        .trait(name: "Completa",      description: "Producto completo: las diez originales",
               enabledTraits: ["Sugerencia", "Logros", "Importacion", "ResumenAnual", "Autores",
                               "Sagas", "Portadas", "ColaLectura", "Exportacion", "Gastos"]),
    ],
    dependencies: [
        .package(url: "https://github.com/uallps/SwiftOpenUI.git", branch: "uallps"),
    ],
    targets: [
        // Sustituye al SwiftUI de Apple: `import SwiftUI` trae SwiftOpenUI y su backend.
        .target(
            name: "SwiftUI",
            dependencies: [.product(name: "SwiftOpenUI", package: "SwiftOpenUI")] + [backend].compactMap { $0 },
            path: "Compat/SwiftUI"
        ),
        .executableTarget(
            name: "BookApp",
            dependencies: ["SwiftUI"],
            path: "BookApp",
            exclude: ["Assets.xcassets"],
            swiftSettings: swiftSettings
        ),
        // Las pruebas (sesión 10): `swift test`, o `swift test --traits Balance` para
        // probar un producto (los #if de las pruebas siguen los traits activos).
        .testTarget(
            name: "BookAppTests",
            dependencies: ["BookApp", "SwiftUI"],
            path: "BookAppTests",
            swiftSettings: swiftSettings
        ),
    ]
)
