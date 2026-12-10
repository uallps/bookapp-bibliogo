# Modelo de características y línea de productos

**Equipo:** Sergio Alías García, Hugo César Sánchez, Arturo Rodríguez Pérez, Javier Campuzano García, Iván Ortega Recena

Estado final de BookApp (BiblioGo) tras las sesiones 3 a 11. La primera versión del modelo, de la sesión 3, está en [SESION-03.md](SESION-03.md).

![Modelo de características de BookApp](FEATURE_MODEL.png)

Fuente: [FEATURE_MODEL.dot](FEATURE_MODEL.dot) (Graphviz). Para regenerar la imagen: `dot -Tpng -Gdpi=150 docs/FEATURE_MODEL.dot -o docs/FEATURE_MODEL.png`.

## Características

| | Característica | Tipo | Trait | Plugin |
|---|---|---|---|---|
| Core | Biblioteca: título, autor, estado; alta, edición, borrado y persistencia JSON | Obligatoria | — | (núcleo) |
| F1 | Progreso de lectura | Común | — | (núcleo) |
| F2 | Notas y citas | Común | — | (núcleo) |
| F3 | Categorías | Común | — | `CategoryPlugin` |
| F4 | Valoraciones | Común | — | (núcleo) |
| F5 | Estadísticas | Común | — | (núcleo) |
| O1 | Sugerencia de próxima lectura, XOR: por tiempo y extensión / aleatoria | Opcional | `Sugerencia` (+ `SugerenciaAleatoria`) | `SuggestionPlugin` |
| O2 | Logros e insignias | Opcional | `Logros` | `AchievementPlugin` |
| O3 | Importación desde CSV | Opcional | `Importacion` | `ImportPlugin` |
| O4 | Resumen anual | Opcional | `ResumenAnual` | `AnnualSummaryPlugin` |
| O5 | Autores | Opcional | `Autores` | `AuthorPlugin` |
| O6 | Sagas y series | Opcional | `Sagas` | `SagaPlugin` |
| O7 | Portadas | Opcional | `Portadas` | `BookCoversPlugin` |
| O8 | Cola de lectura | Opcional | `ColaLectura` | `ReadingQueuePlugin` |
| O9 | Exportación, OR: CSV / Markdown | Opcional | `Exportacion` | `ExportPlugin` |
| O10 | Gasto en libros | Opcional | `Gastos` | `ExpensePlugin` |

Las comunes (F1–F5) van en todos los productos: se compilan siempre y cada una se muestra u oculta en Ajustes (`AppConfig`). Las originales solo se compilan en los productos que las incluyen.

## Restricciones

| Restricción | Dónde se comprueba |
|---|---|
| O3 Importación requiere F3 Categorías | Al arrancar: `ImportPlugin.requires`; si falta, `PluginRegistry.load` lanza `PluginError.missingRequirement` |
| O9 Exportación requiere F3 Categorías | Al arrancar: `ExportPlugin.requires` |
| La sugerencia aleatoria requiere O1 | Al configurar (`enabledTraits` del trait `SugerenciaAleatoria`) y al compilar (`#error` en `PluginManifest.swift`) |
| O1: una sola estrategia (XOR) | Al compilar: `#if SugerenciaAleatoria` elige la estrategia |
| O9: al menos un formato (OR) | En la app: el botón Exportar se desactiva si no hay ningún formato elegido |

Además, hay relaciones opcionales entre originales. No son restricciones: cada plugin busca el otro en el registro y, si el producto no lo lleva, no lo usa.

- O1 propone el primer libro de la cola de lectura (O8).
- O4 muestra el gasto del año (O10) y las sagas terminadas (O6).
- O3 lee el CSV que genera O9.
- O2 añade los logros de cada característica incluida en el producto.

## Productos

| Producto | Características | Trait (Linux y Windows) | Target y esquema (Xcode) |
|---|---|---|---|
| Base | Núcleo y F1–F5 | — | `BookApp` |
| Lector (Sergio) | + O1, O2 | `Lector` | `BookApp Lector` |
| Balance (Hugo) | + O3, O4 | `Balance` | `BookApp Balance` |
| Coleccionista (Arturo) | + O5, O6 | `Coleccionista` | `BookApp Coleccionista` |
| Vitrina (Javier) | + O7, O8 | `Vitrina` | `BookApp Vitrina` |
| Gestor (Iván) | + O9, O10 | `Gestor` | `BookApp Gestor` |
| Completa | + O1–O10 | `Completa` | `BookApp Completa` |

## Cómo se implementa la variabilidad

| Nivel | Mecanismo | Dónde |
|---|---|---|
| Qué se compila | Un trait por original; el código de cada una entre `#if <Trait>` | `Package.swift`; en Xcode, `SWIFT_ACTIVE_COMPILATION_CONDITIONS` de cada target |
| Qué es un producto | Un trait por producto que activa los de sus características (`enabledTraits`) | `Package.swift`; en Xcode, un target y un esquema compartido por producto |
| Cómo se compone | Un plugin por característica, creado por el registro a partir del manifiesto, en el orden de sus `requires` | `PluginManifest.swift`, `PluginRegistry`, `PluginContext` |
| Cómo se integra en la interfaz | El núcleo pide al registro las vistas de los plugins en puntos fijos (fila, detalle, ajustes, biblioteca, barra lateral) | `ViewPlugin`; los avisos de datos, `DataPlugin` |
| Qué se ve al usarla | Un ajuste por característica (mostrar u ocultar) | `AppConfig` (F1–F5) y un ajuste en cada plugin |
| Para qué sistema | Interfaz de Apple en Mac y SwiftOpenUI en Linux y Windows | `#if canImport(SwiftOpenUI)` en cada vista |

## Cómo se comprueba cada producto

- **Pruebas (sesión 10).** `swift test --traits <Producto>` ejecuta las pruebas del núcleo y las de las originales del producto. Las de cada original van dentro de su `#if`. `PluginRegistryTests.productManifestIsValid` comprueba que el manifiesto del producto es válido y lleva sus plugins, en orden.
- **CI.** En cada rama, `ci.yml` compila todos los productos y ejecuta las pruebas del base y de la Completa en macOS, Linux y Windows.
- **Entregas.** `productos.yml` prueba, compila en Release, empaqueta y captura los 7 productos en los 3 sistemas. Al etiquetar una versión (`v*`), publica una release con todos los paquetes.

## Cómo se añade un producto

1. En `Package.swift`, un trait con `enabledTraits` que liste sus características.
2. En Xcode, duplicar un target de producto. En el duplicado, cambiar el nombre, el identificador (`es.ual.BookApp.<Nombre>`) y las condiciones (`<Nombre> <características> $(inherited)`). Después, compartir su esquema.
3. Añadirlo a la matriz de `productos.yml` y a su lista de condiciones de las pruebas en Mac.
