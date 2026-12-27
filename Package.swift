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
    // compilación (#if Progreso, #if Sagas...). Sin traits se compila el producto Base:
    // solo el Core. F1–F5 son comunes (las implementa la línea entera) pero opcionales al
    // configurar; O1–O10 son las originales. En Xcode, cada producto es un target con su
    // esquema compartido.
    traits: [
        // Comunes F1–F5: cada una, hija opcional independiente del Core.
        .trait(name: "Progreso",     description: "F1: progreso de lectura (páginas y porcentaje)"),
        .trait(name: "Notas",        description: "F2: notas y citas"),
        .trait(name: "Categorias",   description: "F3: categorías y filtro de la biblioteca"),
        .trait(name: "Valoraciones", description: "F4: valoraciones y reseñas"),
        .trait(name: "Estadisticas", description: "F5: estadísticas de la biblioteca"),
        // Originales O1–O10. «O3 requiere F3» y «O9 requiere F3»: al activar la original se
        // activa también Categorías (como «Festivos requiere FechasVencimiento» en TaskApp).
        // Además lo comprueban el manifiesto al compilar (#error, para Xcode) y el registro
        // al arrancar (`requires`).
        .trait(name: "Sugerencia",          description: "O1: sugerencia de próxima lectura"),
        .trait(name: "SugerenciaAleatoria", description: "O1a: sugerencia aleatoria (XOR con tiempo y extensión)", enabledTraits: ["Sugerencia"]),
        .trait(name: "Logros",       description: "O2: logros e insignias"),
        .trait(name: "Importacion",  description: "O3: importación de libros desde CSV", enabledTraits: ["Categorias"]),
        .trait(name: "ResumenAnual", description: "O4: resumen del año lector"),
        .trait(name: "Autores",      description: "O5: fichas de autor y filtro por autor"),
        .trait(name: "Sagas",        description: "O6: sagas y series"),
        .trait(name: "Portadas",     description: "O7: foto de la portada"),
        .trait(name: "ColaLectura",  description: "O8: cola de lectura"),
        .trait(name: "Exportacion",  description: "O9: exportación a CSV y Markdown", enabledTraits: ["Categorias"]),
        .trait(name: "Gastos",       description: "O10: gasto en libros"),
        // Productos de la línea (sesión 9): un producto es una selección de características.
        // Común lleva F1–F5; cada miembro del equipo tiene el suyo (Común y sus dos
        // originales) y Premium lo lleva todo. Sin traits, el producto Base.
        .trait(name: "Comun",         description: "Producto Común: el Core y F1–F5",
               enabledTraits: ["Progreso", "Notas", "Categorias", "Valoraciones", "Estadisticas"]),
        .trait(name: "Lector",        description: "Producto de Sergio: Común, sugerencia y logros",
               enabledTraits: ["Comun", "Sugerencia", "Logros"]),
        .trait(name: "Balance",       description: "Producto de Hugo: Común, importación y resumen anual",
               enabledTraits: ["Comun", "Importacion", "ResumenAnual"]),
        .trait(name: "Coleccionista", description: "Producto de Arturo: Común, autores y sagas",
               enabledTraits: ["Comun", "Autores", "Sagas"]),
        .trait(name: "Vitrina",       description: "Producto de Javier: Común, portadas y cola de lectura",
               enabledTraits: ["Comun", "Portadas", "ColaLectura"]),
        .trait(name: "Gestor",        description: "Producto de Iván: Común, exportación y gastos",
               enabledTraits: ["Comun", "Exportacion", "Gastos"]),
        .trait(name: "Premium",       description: "Producto Premium: F1–F5 y las diez originales",
               enabledTraits: ["Comun", "Sugerencia", "Logros", "Importacion", "ResumenAnual", "Autores",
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
