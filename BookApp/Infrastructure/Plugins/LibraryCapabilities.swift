import Foundation

// Datos que una característica ofrece a las demás sin que ninguna nombre a otra.
//
// Son contratos del núcleo: unas características los cumplen y otras los piden al
// registro (`registry.provider(PageProvider.self)`). Si el producto no lleva ninguna
// característica que lo cumpla, el registro devuelve nil y quien lo pide sigue
// funcionando sin ese dato. Ninguna característica nombra a otra: solo al contrato.

/// Las páginas de los libros (la característica de progreso de lectura).
protocol PageProvider: AnyObject {
    /// Página actual y total de páginas de un libro, si se conocen.
    func pages(for bookID: UUID) -> (current: Int, total: Int)?
    /// Apunta las páginas de un libro (por ejemplo, al importarlo).
    func setPages(current: Int, total: Int, for bookID: UUID)
}

/// Las valoraciones de los libros (la característica de valoraciones).
protocol RatingProvider: AnyObject {
    /// Media de estrellas (1–5) de un libro, si tiene valoraciones.
    func averageRating(for bookID: UUID) -> Double?
    /// Añade una valoración propia (por ejemplo, al importar un libro).
    func addRating(_ stars: Int, comment: String, for bookID: UUID)
}

/// Las categorías de los libros (la característica de categorías).
protocol CategoryProvider: AnyObject {
    /// Nombres de las categorías de un libro.
    func categoryNames(for bookID: UUID) -> [String]
    /// Pone a un libro la categoría con ese nombre, y la crea si no existe.
    func assignCategory(named name: String, to bookID: UUID)
}

/// El siguiente libro que conviene leer, según el orden que haya decidido el usuario
/// (por ejemplo, en una cola de lectura). Lo puede usar quien sugiere qué leer.
protocol NextBookProvider: AnyObject {
    /// El siguiente libro de entre estos, o nil si no hay ninguno (o la característica
    /// está apagada en Ajustes).
    func suggestedNextBook(in books: [Book]) -> Book?
}

// MARK: - Aportaciones a otras pantallas

/// Una cifra de un año (lo gastado en libros, las sagas terminadas...), para un resumen.
struct YearlyFigure: Identifiable {
    let id: String
    let label: String
    let value: String
    let systemImage: String
}

/// Una característica que aporta una cifra al resumen de un año. Quien hace el resumen
/// las pide al registro sin saber quién se las da.
protocol YearlyFigureProvider: AnyObject {
    /// Su cifra de ese año, o nil si no tiene (o la característica está apagada).
    /// - Parameter finishDate: cuándo se terminó cada libro, si se sabe.
    func yearlyFigure(in year: Int, finishDate: (UUID) -> Date?, calendar: Calendar) -> YearlyFigure?
}

/// Una meta que una característica propone al usuario: «Registra tu avance en un libro»,
/// «Crea tu primera saga»... La lleva un contador (`current`) hasta un objetivo (`target`).
struct Milestone: Identifiable {
    let id: String
    let title: String
    let description: String
    let systemImage: String
    let target: Int
    let current: Int
}

/// Una característica que propone metas. Quien las reúne (los logros) no sabe de quién
/// son: cada característica define las suyas en su carpeta.
protocol MilestoneProvider: FeaturePlugin {
    /// Sus metas ahora mismo (ninguna si la característica está apagada en Ajustes).
    var milestones: [Milestone] { get }
}
