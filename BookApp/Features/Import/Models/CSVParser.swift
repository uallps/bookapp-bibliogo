#if Importacion
import Foundation

/// O3 Importación: lector de CSV según la RFC 4180, la misma norma que usa la
/// exportación (O9): campos separados por comas, entre comillas si contienen comas,
/// comillas o saltos de línea, y las comillas dentro de un campo duplicadas ("").
///
/// También acepta lo que suelen generar las hojas de cálculo en español: punto y coma
/// como separador (se detecta en la primera fila), saltos de línea de Windows y la
/// marca BOM al principio del fichero.
enum CSVParser {
    /// Las filas del texto, cada una con sus campos. Las filas vacías se ignoran.
    static func parse(_ text: String) -> [[String]] {
        var content = text
        if content.hasPrefix("\u{FEFF}") {
            content.removeFirst()
        }
        let separator = detectSeparator(in: content)

        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var characters = Array(content)
        // Un salto final asegura que la última fila se cierra.
        characters.append("\n")

        var index = 0
        while index < characters.count {
            let character = characters[index]
            if inQuotes {
                if character == "\"" {
                    let nextIsQuote = index + 1 < characters.count && characters[index + 1] == "\""
                    if nextIsQuote {
                        field.append("\"")
                        index += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
            } else if character == "\"" {
                inQuotes = true
            } else if character == separator {
                row.append(field)
                field = ""
            } else if character == "\n" || character == "\r\n" || character == "\r" {
                row.append(field)
                field = ""
                if !row.allSatisfy({ $0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                    rows.append(row)
                }
                row = []
            } else {
                field.append(character)
            }
            index += 1
        }
        return rows
    }

    /// Coma por defecto; punto y coma si la primera fila no tiene comas y sí punto y coma.
    static func detectSeparator(in text: String) -> Character {
        let firstLine = text.prefix { $0 != "\n" && $0 != "\r\n" && $0 != "\r" }
        if !firstLine.contains(","), firstLine.contains(";") {
            return ";"
        }
        return ","
    }
}
#endif
