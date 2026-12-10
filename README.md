# BookApp (BiblioGo)

Práctica en grupo de **Líneas de Productos Software** (UAL, curso 2026-27): una familia de aplicaciones de seguimiento de lectura que comparten un mismo núcleo y se diferencian en sus características opcionales.

Sigue la estructura del ejemplo del profesor, [TaskApp 2026](https://github.com/uallps/TaskApp-2026): MVVM con `@Observable`, feature flags, traits de compilación y plugins.

## Cómo se ejecuta

El mismo código de la carpeta `BookApp/` funciona en los tres sistemas:

| Sistema | Cómo se ejecuta | Interfaz |
|---|---|---|
| macOS | Abrir `BookApp.xcodeproj` en Xcode, elegir el scheme y pulsar ▶ | SwiftUI de Apple |
| Linux | `swift run BookApp` (necesita `libgtk-4-dev` y `libfontconfig-dev`) | [SwiftOpenUI](https://github.com/uallps/SwiftOpenUI) con GTK 4 |
| Windows | `swift run BookApp` (Swift **6.3.3**, modo desarrollador activado y `git config --global core.symlinks true`) | SwiftOpenUI con Win32 |

## Productos

Un producto es una selección de características. El Base es solo el Core; el Común añade las cinco comunes (F1–F5); cada miembro del equipo tiene el suyo (el Común y sus dos originales), y el Premium lo lleva todo. En `Package.swift` cada producto es un trait que activa las de sus características (`enabledTraits`); en Xcode, un target con su esquema compartido.

| Producto | Características | Xcode (Mac) | Linux y Windows |
|---|---|---|---|
| Base | Solo el Core | esquema `BookApp` | `swift run BookApp` |
| Común | Core y F1–F5 | esquema `BookApp Comun` | `swift run --traits Comun BookApp` |
| Lector (Sergio) | Común, O1 Sugerencia y O2 Logros | esquema `BookApp Lector` | `swift run --traits Lector BookApp` |
| Balance (Hugo) | Común, O3 Importación y O4 Resumen anual | esquema `BookApp Balance` | `swift run --traits Balance BookApp` |
| Coleccionista (Arturo) | Común, O5 Autores y O6 Sagas | esquema `BookApp Coleccionista` | `swift run --traits Coleccionista BookApp` |
| Vitrina (Javier) | Común, O7 Portadas y O8 Cola de lectura | esquema `BookApp Vitrina` | `swift run --traits Vitrina BookApp` |
| Gestor (Iván) | Común, O9 Exportación y O10 Gastos | esquema `BookApp Gestor` | `swift run --traits Gestor BookApp` |
| Premium | Core, F1–F5 y las diez originales | esquema `BookApp Premium` | `swift run --traits Premium BookApp` |

Una característica suelta también se puede probar con su trait (`swift run --traits Progreso BookApp`, `--traits Sagas`...), y la otra opción del XOR de O1 con `--traits SugerenciaAleatoria`.

**CI y entregas.** En cada rama de trabajo, `ci.yml` compila el Base y el Premium en Xcode y todos los productos en Linux, ejecuta las pruebas (base y Premium), arranca el producto base en Linux y le pasa la prueba de clics en Windows. En `main`, en las PR a `main` y en las etiquetas, `productos.yml` prueba cada producto en los tres sistemas y, si pasa, lo compila en Release, lo empaqueta y hace una captura. En una PR a `main` deja un comentario con los enlaces a los paquetes. Al subir una etiqueta `v*` (por ejemplo, `v1.0.0`) crea una release de GitHub con todos los paquetes.

## Características

| | Característica | Cómo varía | Responsable |
|---|---|---|---|
| Core | Biblioteca: libros con título, autor y estado; alta, edición, cambio de estado y borrado | Siempre | |
| Persistencia | Dónde se guardan los libros, XOR: JSON o SwiftData (solo en Apple) | Siempre; se elige en Ajustes (en Linux y Windows, siempre JSON) | |
| F1 | Progreso de lectura: total de páginas, página actual y porcentaje | Trait `Progreso`; se muestra u oculta en Ajustes | Hugo |
| F2 | Notas y citas | Trait `Notas`; ídem | Sergio |
| F3 | Categorías y filtro de la biblioteca | Trait `Categorias`; ídem | Arturo |
| F4 | Valoraciones y reseñas | Trait `Valoraciones`; ídem | Javier |
| F5 | Estadísticas: total de libros y cuántos hay en cada estado | Trait `Estadisticas`; ídem | Iván |
| O1 | Sugerencia de próxima lectura (XOR: aleatoria / por tiempo y extensión) | Trait `Sugerencia`; con `SugerenciaAleatoria`, la aleatoria | Sergio |
| O2 | Logros e insignias: solo aparecen los de las características incluidas en el producto | Trait `Logros` | Sergio |
| O3 | Importación de libros desde CSV, con el mismo formato que la exportación | Trait `Importacion` | Hugo |
| O4 | Resumen anual: libros terminados, páginas y lo más destacado de un año | Trait `ResumenAnual` | Hugo |
| O5 | Autores: ficha de cada autor y filtro por autor | Trait `Autores` | Arturo |
| O6 | Sagas y series: libros agrupados en orden y cuál toca leer después | Trait `Sagas` | Arturo |
| O7 | Foto de la portada | Trait `Portadas` | Javier |
| O8 | Cola de lectura: orden de los próximos libros | Trait `ColaLectura` | Javier |
| O9 | Exportación (OR: CSV / Markdown) | Trait `Exportacion` | Iván |
| O10 | Gasto en libros: precio de cada libro y gasto por año | Trait `Gastos` | Iván |

Las comunes son opcionales al configurar y obligatorias de implementar: cada una es una hija opcional independiente del Core, y sin ninguna queda el producto Base.

Algunas características se aprovechan de otras cuando están en el mismo producto: el resumen anual suma las páginas, busca el mejor valorado e incluye el gasto del año y las sagas terminadas; la sugerencia propone el primer libro de la cola de lectura; y los logros reúnen las metas de todas. Ninguna nombra a la otra: lo piden al registro mediante contratos del núcleo (ver «Plugins»).

El modelo de características final, con las restricciones y los productos, está en [`docs/MODELO.md`](docs/MODELO.md). El de la sesión 3, con la primera versión de las originales, sigue en [`docs/SESION-03.md`](docs/SESION-03.md).

## Dos interfaces

En Mac la app usa la interfaz de BiblioGo (vistas `apple…Body`, bajo `#if !canImport(SwiftOpenUI)`); en Linux y Windows, una versión más sencilla (vistas `openUI…Body`). Cada característica tiene que integrarse en las dos. La CI prueba con clics la de Windows; la de Mac hay que revisarla a mano.

## Estructura

```
BookApp/
├── Application/       BookApp (@main), PluginManifest, AppConfig (ajustes del Core), Theme
├── Core/              Models (Book, ReadingStatus), ViewModels, Views
├── Features/          Una carpeta por característica (Progress, Notes, Categories...)
└── Infrastructure/    Persistence (StorageProvider, JSON, SwiftData, Mock, StorageType) y Plugins (registro, protocolos y contratos)
BookAppTests/          Pruebas (Swift Testing): núcleo, registro y un fichero por característica
```

## Pruebas (desde la sesión 10)

Las pruebas usan [Swift Testing](https://developer.apple.com/documentation/testing) (`@Suite`, `@Test`, `#expect`) y están en `BookAppTests/`, fuera de la app.

| Sistema | Cómo se ejecutan |
|---|---|
| macOS | En Xcode, ⌘U con el esquema `BookApp` (o el rombo de cada prueba): prueba el producto base. Los demás productos los prueba `productos.yml` con las condiciones de cada uno |
| Linux y Windows | `swift test` (producto base) o `swift test --traits Balance` (un producto) |

Las pruebas de una característica van dentro de su `#if` (`#if Importacion`), como su código: `swift test --traits Balance` ejecuta las del núcleo y las de O3 y O4. La prueba más importante de la línea es `productManifestIsValid` (en `PluginRegistryTests`): carga el manifiesto del producto y comprueba que es válido y lleva sus plugins, en orden. Se ejecuta una vez por producto en `productos.yml`.

| Fichero | Qué prueba |
|---|---|
| `TestDoubles.swift` | Dobles: espías de almacenamiento (`SpyStorageProvider`, `SpyCategoryStorageProvider`), `SpyDataPlugin`, dobles de los contratos (`FakePageProvider`, `FakeRatingProvider`, `FakeCategoryProvider`, `FakeNextBookProvider`), carpetas temporales y ajustes propios |
| `BookTests.swift` | Modelo del Core: estados y libros |
| `BookListViewModelTests.swift` | ViewModel: cargar, cambiar la lista, guardar y avisar a los plugins |
| `JSONStorageProviderTests.swift` | Ficheros JSON, en una carpeta temporal |
| `AppConfigTests.swift` | Ajustes que se conservan al volver a abrir la app |
| `PluginRegistryTests.swift` | Registro: orden de creación, `requires`, círculos y el manifiesto del producto |
| `ProgressPluginTests.swift` | F1 Progreso: porcentaje, datos, borrado de libros, `PageProvider` y ajuste |
| `NotesPluginTests.swift` | F2 Notas y citas: datos, cita reciente, borrado de libros y ajuste |
| `CategoryPluginTests.swift` | F3 Categorías: datos, filtro, borrado de libros, `CategoryProvider` y ajuste |
| `RatingsPluginTests.swift` | F4 Valoraciones: media, datos, borrado de libros, `RatingProvider` y ajuste |
| `StatisticsPluginTests.swift` | F5 Estadísticas: cifras por estado, pantalla y ajuste |
| `SuggestionTests.swift` | O1 Sugerencia: las dos estrategias y el plugin (con O8, el primer libro de la cola) |
| `AchievementTests.swift` | O2 Logros: el catálogo según las características del producto y el plugin |
| `ImportTests.swift` | O3 Importación: lector de CSV, importador y plugin (con O9, importar lo exportado; con O2, su logro) |
| `AnnualSummaryTests.swift` | O4 Resumen anual: cifras del año y plugin (con O10 y O6, sus cifras extra) |
| `AuthorTests.swift` | O5 Autores: fichas, autores de la biblioteca y plugin |
| `SagaTests.swift` | O6 Sagas: orden de los libros, progreso y plugin |
| `BookCoversTests.swift` | O7 Portadas: portadas guardadas y plugin (sin búsquedas por red) |
| `ReadingQueueTests.swift` | O8 Cola de lectura: orden de la cola y plugin |
| `ExportTests.swift` | O9 Exportación: CSV y Markdown, y plugin (en una carpeta temporal) |
| `ExpenseTests.swift` | O10 Gastos: precios, totales por año y plugin |

En total, unas 230 pruebas (`@Test`, contando una vez las que se repiten con varios datos); cada producto ejecuta las del núcleo y las de sus originales.

Para que el código se pueda probar sin tocar los datos de verdad:

- `BookListViewModel(storageProvider:registry:)`: en las pruebas se le pasa un espía y un registro propio (`PluginRegistry()`), no el compartido.
- `lastSave`: el último guardado del ViewModel (y de los plugins con datos). Cada guardado espera al anterior, así que `await viewModel.lastSave?.value` espera a todos antes de mirar qué se ha guardado.
- Los almacenamientos JSON aceptan `directory:`: las pruebas escriben en una carpeta temporal, nunca en Documentos.
- Los ajustes (`AppConfig` y los de cada plugin) reciben unos `UserDefaults` propios de cada suite.
- Los modelos son `Equatable`, para comparar listas enteras con `#expect`.

Para probar una característica nueva: un fichero `BookAppTests/<Característica>Tests.swift` entre `#if <Trait>` y `#endif`, con un espía de su almacenamiento y el plugin creado con su init designado (el que recibe sus dependencias), y el nombre de su plugin en `productManifestIsValid`. Si usa datos de otra característica, registra en el registro de la prueba el doble de su contrato (`FakePageProvider`...): así sus pruebas pasan en cualquier producto.

Las vistas tienen vistas previas (`#Preview`) con datos en memoria (`MockStorageProvider`) para verlas en el lienzo de Xcode sin ejecutar la app; en Linux y Windows solo se comprueba que compilan.

## Plugins (desde la sesión 7; registro por manifiesto desde la sesión 11)

Cada característica (F1–F5 y las originales) es un plugin en su carpeta de `Features/`, con todo su código dentro de su `#if <Trait>`. El núcleo no nombra ningún plugin: los pide al registro (`PluginRegistry.shared`) y muestra lo que le devuelve. El Core solo conoce los libros (`BookListViewModel`, `StorageProvider`); los datos de cada característica los guarda su plugin en su propio fichero, enlazados por el id del libro.

`BookApp/Application/PluginManifest.swift` es el único fichero que nombra los plugins: la lista de tipos del producto, con un `#if` por característica. Al arrancar, el registro (`PluginRegistry.load`) comprueba que cada plugin tiene los que requiere (`requires`), los crea en ese orden y les pasa un `PluginContext` con la configuración, la biblioteca y el registro. Si falta un plugin requerido, o dos se requieren en círculo, lanza `PluginError` y la app no arranca.

| Plugin | Característica (trait) | Requiere |
|---|---|---|
| `ProgressPlugin` | F1 `Progreso` | — |
| `NotesPlugin` | F2 `Notas` | — |
| `CategoryPlugin` | F3 `Categorias` | — |
| `RatingsPlugin` | F4 `Valoraciones` | — |
| `StatisticsPlugin` | F5 `Estadisticas` | — |
| `SuggestionPlugin` | O1 `Sugerencia` | — |
| `AchievementPlugin` | O2 `Logros` | — |
| `ImportPlugin` | O3 `Importacion` | `CategoryPlugin`: crea y enlaza las categorías de los libros importados |
| `AnnualSummaryPlugin` | O4 `ResumenAnual` | — |
| `AuthorPlugin` | O5 `Autores` | — |
| `SagaPlugin` | O6 `Sagas` | — |
| `BookCoversPlugin` | O7 `Portadas` | — |
| `ReadingQueuePlugin` | O8 `ColaLectura` | — |
| `ExportPlugin` | O9 `Exportacion` | `CategoryPlugin`: exporta las categorías de cada libro |
| `ExpensePlugin` | O10 `Gastos` | — |

Las restricciones «requiere» se comprueban en tres sitios: al configurar (en `Package.swift`, activar `Importacion` o `Exportacion` activa `Categorias`, y `SugerenciaAleatoria` activa `Sugerencia`), al compilar (`#error` en el manifiesto, para los productos de Xcode) y al arrancar (`requires` en el registro).

Las relaciones opcionales no son `requires`: quien usa un dato de otra característica lo pide al registro por un contrato del núcleo (`Infrastructure/Plugins/LibraryCapabilities.swift`), sin nombrarla. Si el producto no lleva ninguna característica que lo cumpla, el registro devuelve nil y quien lo pide sigue funcionando sin ese dato.

| Contrato | Lo cumple | Lo usan |
|---|---|---|
| `PageProvider` (páginas de un libro) | F1 | O1 (por tiempo), O3, O4, O9 |
| `RatingProvider` (valoración media) | F4 | O3, O4, O5, O9 |
| `CategoryProvider` (categorías de un libro) | F3 | O3, O9 |
| `NextBookProvider` (siguiente libro) | O8 | O1 |
| `YearlyFigureProvider` (una cifra de un año) | O6, O10 | O4 |
| `MilestoneProvider` (metas) | F1–F5 y las originales | O2 |

Por eso «la prueba del algodón» se cumple: el nombre de una característica solo aparece en su carpeta, en el manifiesto y, si es requerida, en el `requires` de quien la requiere.

Para añadir un plugin: una carpeta en `Features/`, una clase que cumpla `DataPlugin`, `ViewPlugin` o las dos, con su `init(context:)` (y `requires` si necesita otro), y un bloque `#if` en el manifiesto.

| Protocolo | Para qué | Métodos |
|---|---|---|
| `DataPlugin` | Mantener sus datos al día | `willDeleteBook`, `didDeleteBook`, `didChangeStatus` |
| `ViewPlugin` | Aportar vistas en puntos fijos | `bookRowView(for:)`, `bookDetailView(for:)`, `settingsView()`, `libraryView()`, `filterBooks(_:)`, `screenTitle`, `screenView()` y `bookCoverView(for:width:height:)` |

Las cinco vistas son obligatorias: en los puntos que no usa, el plugin devuelve `EmptyView()` (por ejemplo, `func screenView() -> EmptyView { EmptyView() }`) y el registro no lo muestra. No llevan versión por defecto porque Swift la elegiría en lugar de la del plugin y su vista no se vería. `filterBooks`, `screenTitle`, `isEnabled` y `bookCoverView` sí tienen versión por defecto (`bookCoverView` devuelve `AnyView?`, sin tipo asociado, y nil significa que el plugin no cambia la portada; lo usa O7 Portadas). `isEnabled` decide si sus vistas se ven (normalmente, un ajuste); su ajuste se ve siempre. F1 Progreso es el ejemplo completo y más corto: datos propios, aviso al borrar un libro, vistas, ajuste, contrato (`PageProvider`) y metas.

- Si el plugin necesita los libros o cambiarlos (por ejemplo, empezar a leer uno), los toma de la biblioteca de su contexto: `context.library`.
- Los plugins ya no se ponen en el entorno con `.environment(...)`: sus vistas reciben el plugin o sus datos como parámetros.

## Flujo de trabajo

- `main`: solo las entregas finales.
- `develop`: integración; aquí llegan las PR.
- `feat-<usuario>`: la rama de cada miembro, a partir de `develop`. Cuando tiene sus dos características, PR a `develop`.
- `<usuario>/feat-<nombre>`: una rama por característica, a partir de la rama del miembro. Se fusiona en ella y se borra.

Cada PR se compila y se prueba en la CI en macOS, Linux y Windows, con el producto Base y con el Premium. Antes de abrir una PR, `swift test --traits Premium` tiene que pasar.
