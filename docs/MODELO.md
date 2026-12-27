# Modelo de características y línea de productos

**Equipo:** Sergio Alías García, Hugo César Sánchez, Arturo Rodríguez Pérez, Javier Campuzano García, Iván Ortega Recena

Estado final de BookApp (BiblioGo) tras las sesiones 3 a 11. La primera versión del modelo, de la sesión 3, está en [SESION-03.md](SESION-03.md).

![Modelo de características de BookApp](FEATURE_MODEL.png)

El Core y la persistencia van siempre; F1–F5 y las originales se eligen al configurar cada producto. Bajo cada característica, su responsable.

Fuente: [FEATURE_MODEL.svg](FEATURE_MODEL.svg), que se puede editar y poner en una diapositiva sin perder calidad. Para regenerar la imagen: `rsvg-convert -w 1920 docs/FEATURE_MODEL.svg -o docs/FEATURE_MODEL.png`.

## Características

| | Característica | Tipo | Trait | Plugin |
|---|---|---|---|---|
| Core | Biblioteca: id, título no vacío, autor opcional, estado; añadir, listar, editar, cambiar de estado, borrar y guardar | Obligatoria | — | (núcleo) |
| Persistencia | Dónde se guardan los libros, XOR: JSON / SwiftData (solo en Apple) | Obligatoria | — (se elige en Ajustes) | `StorageProvider`: `JSONStorageProvider` o `SwiftDataStorageProvider` |
| F1 | Progreso de lectura: total de páginas, página actual y porcentaje | Común, opcional | `Progreso` | `ProgressPlugin` |
| F2 | Notas y citas | Común, opcional | `Notas` | `NotesPlugin` |
| F3 | Categorías y filtro de la biblioteca | Común, opcional | `Categorias` | `CategoryPlugin` |
| F4 | Valoraciones y reseñas | Común, opcional | `Valoraciones` | `RatingsPlugin` |
| F5 | Estadísticas: total y número de libros por estado | Común, opcional | `Estadisticas` | `StatisticsPlugin` |
| O1 | Sugerencia de próxima lectura, XOR: por tiempo y extensión / aleatoria | Original | `Sugerencia` (+ `SugerenciaAleatoria`) | `SuggestionPlugin` |
| O2 | Logros e insignias | Original | `Logros` | `AchievementPlugin` |
| O3 | Importación desde CSV | Original | `Importacion` | `ImportPlugin` |
| O4 | Resumen anual | Original | `ResumenAnual` | `AnnualSummaryPlugin` |
| O5 | Autores | Original | `Autores` | `AuthorPlugin` |
| O6 | Sagas y series | Original | `Sagas` | `SagaPlugin` |
| O7 | Portadas | Original | `Portadas` | `BookCoversPlugin` |
| O8 | Cola de lectura | Original | `ColaLectura` | `ReadingQueuePlugin` |
| O9 | Exportación, OR: CSV / Markdown | Original | `Exportacion` | `ExportPlugin` |
| O10 | Gasto en libros | Original | `Gastos` | `ExpensePlugin` |

Las comunes (F1–F5) son opcionales al configurar y obligatorias de implementar: cada una es una hija opcional independiente del Core, sin grupo OR, para que exista el producto Base (solo el Core). Cada característica, común u original, solo se compila en los productos que la llevan, y además se muestra u oculta en Ajustes.

## Restricciones

| Restricción | Dónde se comprueba |
|---|---|
| O3 Importación requiere F3 Categorías | Al configurar (`Importacion` activa `Categorias` en `Package.swift`), al compilar (`#error` en `PluginManifest.swift`) y al arrancar (`ImportPlugin.requires`: si falta, `PluginRegistry.load` lanza `PluginError.missingRequirement`) |
| O9 Exportación requiere F3 Categorías | Igual: `enabledTraits`, `#error` y `ExportPlugin.requires` |
| La sugerencia aleatoria requiere O1 (es su hija en el diagrama) | Al configurar (`enabledTraits` del trait `SugerenciaAleatoria`) y al compilar (`#error`) |
| O1: una sola estrategia (XOR) | Al compilar: `#if SugerenciaAleatoria` elige la estrategia |
| Persistencia: un solo almacenamiento (XOR) | En la app: `AppConfig.storageType` (un enum) y un selector en Ajustes; SwiftData solo existe con `#if canImport(SwiftData)` |
| O9: al menos un formato (OR) | En la app: el botón Exportar se desactiva si no hay ningún formato elegido |

Además, hay relaciones opcionales. No son restricciones: quien usa un dato de otra característica lo pide al registro por un contrato del núcleo (`Infrastructure/Plugins/LibraryCapabilities.swift`), sin nombrarla, y si el producto no la lleva sigue funcionando sin ese dato.

| Contrato | Lo cumple | Lo usan |
|---|---|---|
| `PageProvider` | F1 Progreso | O1 (por tiempo y extensión), O3, O4 (páginas del año), O9 |
| `RatingProvider` | F4 Valoraciones | O3, O4 (mejor valorado), O5 (media por autor), O9 |
| `CategoryProvider` | F3 Categorías | O3, O9 |
| `NextBookProvider` | O8 Cola de lectura | O1 (propone el primero de la cola) |
| `YearlyFigureProvider` | O6 Sagas, O10 Gastos | O4 (sagas terminadas y gasto del año) |
| `MilestoneProvider` | F1–F5 y las originales | O2 Logros (reúne las metas de todas) |

## Productos

| Producto | Características | Trait (Linux y Windows) | Target y esquema (Xcode) |
|---|---|---|---|
| Base | Solo el Core | — | `BookApp` |
| Común | Core y F1–F5 | `Comun` | `BookApp Comun` |
| Lector (Sergio) | Común + O1, O2 | `Lector` | `BookApp Lector` |
| Balance (Hugo) | Común + O3, O4 | `Balance` | `BookApp Balance` |
| Coleccionista (Arturo) | Común + O5, O6 | `Coleccionista` | `BookApp Coleccionista` |
| Vitrina (Javier) | Común + O7, O8 | `Vitrina` | `BookApp Vitrina` |
| Gestor (Iván) | Común + O9, O10 | `Gestor` | `BookApp Gestor` |
| Premium | Core, F1–F5 y O1–O10 | `Premium` | `BookApp Premium` |

## Cómo se implementa la variabilidad

| Nivel | Mecanismo | Dónde |
|---|---|---|
| Qué se compila | Un trait por característica; su código, entero, entre `#if <Trait>` | `Package.swift`; en Xcode, `SWIFT_ACTIVE_COMPILATION_CONDITIONS` de cada target |
| Qué es un producto | Un trait por producto que activa los de sus características (`enabledTraits`) | `Package.swift`; en Xcode, un target y un esquema compartido por producto |
| Cómo se compone | Un plugin por característica, creado por el registro a partir del manifiesto, en el orden de sus `requires` | `PluginManifest.swift`, `PluginRegistry`, `PluginContext` |
| Cómo se integra en la interfaz | El núcleo pide al registro las vistas de los plugins en puntos fijos (fila, detalle, ajustes, biblioteca, barra lateral) | `ViewPlugin`; los avisos de datos (borrar un libro, cambiar su estado), `DataPlugin` |
| Cómo se hablan las características | Contratos del núcleo que el registro resuelve (`registry.provider(...)`) | `LibraryCapabilities.swift` |
| Qué se ve al usarla | Un ajuste por característica (mostrar u ocultar), guardado por su plugin | `settingsView()` de cada plugin; `AppConfig` solo lleva el del autor (Core) |
| Dónde se guardan los libros | XOR de persistencia: el ViewModel solo conoce `StorageProvider`; `StorageType` da el elegido en Ajustes | `Infrastructure/Persistence/` |
| Para qué sistema | Interfaz de Apple en Mac y SwiftOpenUI en Linux y Windows; SwiftData solo en Apple | `#if canImport(SwiftOpenUI)`, `#if canImport(SwiftData)` |

## Cómo se comprueba cada producto

- **Pruebas (sesión 10).** `swift test --traits <Producto>` ejecuta las pruebas del núcleo y las de las originales del producto. Las de cada original van dentro de su `#if`. `PluginRegistryTests.productManifestIsValid` comprueba que el manifiesto del producto es válido y lleva sus plugins, en orden.
- **CI.** En cada rama, `ci.yml` compila todos los productos y ejecuta las pruebas del Base y del Premium en macOS, Linux y Windows.
- **Entregas.** `productos.yml` prueba, compila en Release, empaqueta y captura los 8 productos en los 3 sistemas. Al etiquetar una versión (`v*`), publica una release con todos los paquetes.

## Cómo se añade un producto

1. En `Package.swift`, un trait con `enabledTraits` que liste sus características (por ejemplo, `Comun` y dos originales).
2. En Xcode, duplicar un target de producto. En el duplicado, cambiar el nombre, el identificador (`es.ual.BookApp.<Nombre>`) y las condiciones (`<Nombre> <características> $(inherited)`). Después, compartir su esquema.
3. Añadirlo a la matriz de `productos.yml` y a su lista de condiciones de las pruebas en Mac.
