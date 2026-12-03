#if Portadas
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Resultado de buscar una portada en internet.
struct FetchedCoverResult {
    let imageData: Data
    let sourceURL: String
}

/// Busca y descarga la portada de un libro a partir de su título y autor
/// usando Apple Books (iTunes Search API), con Open Library y Google Books como respaldo.
enum CoverSearchService {
    static func fetchCover(title: String, author: String?) async -> FetchedCoverResult? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return nil }
        let cleanAuthor = author?.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Apple Books (rápido, fiable y con portadas de alta resolución)
        if let url = await searchAppleBooks(title: cleanTitle, author: cleanAuthor),
           let data = await downloadImage(from: url) {
            return FetchedCoverResult(imageData: data, sourceURL: url.absoluteString)
        }

        if let cleanAuthor, !cleanAuthor.isEmpty,
           let url = await searchAppleBooks(title: cleanTitle, author: nil),
           let data = await downloadImage(from: url) {
            return FetchedCoverResult(imageData: data, sourceURL: url.absoluteString)
        }

        // 2. Open Library con título y autor
        if let url = await searchOpenLibrary(title: cleanTitle, author: cleanAuthor),
           let data = await downloadImage(from: url) {
            return FetchedCoverResult(imageData: data, sourceURL: url.absoluteString)
        }

        // 3. Open Library solo con título
        if let cleanAuthor, !cleanAuthor.isEmpty,
           let url = await searchOpenLibrary(title: cleanTitle, author: nil),
           let data = await downloadImage(from: url) {
            return FetchedCoverResult(imageData: data, sourceURL: url.absoluteString)
        }

        // 4. Google Books como respaldo
        if let url = await searchGoogleBooks(title: cleanTitle, author: cleanAuthor),
           let data = await downloadImage(from: url) {
            return FetchedCoverResult(imageData: data, sourceURL: url.absoluteString)
        }

        return nil
    }

    // MARK: - Apple Books (iTunes Search API)

    private static func searchAppleBooks(title: String, author: String?) async -> URL? {
        let term = [title, author]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "ebook"),
            URLQueryItem(name: "country", value: "es"),
            URLQueryItem(name: "limit", value: "5")
        ]

        guard let url = components?.url else { return nil }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            let decoded = try JSONDecoder().decode(ITunesSearchResponse.self, from: data)
            for item in decoded.results {
                if let raw = item.artworkUrl100 ?? item.artworkUrl60 {
                    let hiRes = raw
                        .replacingOccurrences(of: "100x100bb", with: "600x600bb")
                        .replacingOccurrences(of: "60x60bb", with: "600x600bb")
                    if let imageURL = URL(string: hiRes) {
                        return imageURL
                    }
                }
            }
        } catch {
            print("Apple Books error: \(error)")
        }
        return nil
    }

    // MARK: - Open Library

    private static func searchOpenLibrary(title: String, author: String?) async -> URL? {
        var components = URLComponents(string: "https://openlibrary.org/search.json")
        var queryItems = [
            URLQueryItem(name: "title", value: title),
            URLQueryItem(name: "limit", value: "5")
        ]
        if let author, !author.isEmpty {
            queryItems.append(URLQueryItem(name: "author", value: author))
        }
        components?.queryItems = queryItems

        guard let url = components?.url else { return nil }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 8
            request.setValue("BiblioGo/1.0 (BookApp)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: request)
            let response = try JSONDecoder().decode(OpenLibraryResponse.self, from: data)
            if let coverID = response.docs.compactMap(\.cover_i).first {
                return URL(string: "https://covers.openlibrary.org/b/id/\(coverID)-L.jpg")
            }
        } catch {
            print("Open Library error: \(error)")
        }
        return nil
    }

    // MARK: - Google Books (respaldo)

    private static func searchGoogleBooks(title: String, author: String?) async -> URL? {
        var query = "intitle:\(title)"
        if let author, !author.isEmpty {
            query += "+inauthor:\(author)"
        }
        var components = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: "5")
        ]

        guard let url = components?.url else { return nil }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            let decoded = try JSONDecoder().decode(GoogleBooksResponse.self, from: data)
            for item in decoded.items ?? [] {
                if let raw = item.volumeInfo.imageLinks?.thumbnail ?? item.volumeInfo.imageLinks?.smallThumbnail {
                    let https = raw.replacingOccurrences(of: "http://", with: "https://")
                    if let imageURL = URL(string: https) {
                        return imageURL
                    }
                }
            }
        } catch {
            print("Google Books error: \(error)")
        }
        return nil
    }

    private static func downloadImage(from url: URL) async -> Data? {
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.setValue("BiblioGo/1.0 (BookApp)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            return data.isEmpty ? nil : data
        } catch {
            print("Error descargando portada: \(error)")
            return nil
        }
    }
}

private struct ITunesSearchResponse: Decodable {
    let results: [ITunesBookItem]
}

private struct ITunesBookItem: Decodable {
    let artworkUrl100: String?
    let artworkUrl60: String?
}

private struct OpenLibraryResponse: Decodable {
    let docs: [OpenLibraryDoc]
}

private struct OpenLibraryDoc: Decodable {
    let cover_i: Int?
}

private struct GoogleBooksResponse: Decodable {
    let items: [GoogleBookItem]?
}

private struct GoogleBookItem: Decodable {
    let volumeInfo: GoogleVolumeInfo
}

private struct GoogleVolumeInfo: Decodable {
    let imageLinks: GoogleImageLinks?
}

private struct GoogleImageLinks: Decodable {
    let thumbnail: String?
    let smallThumbnail: String?
}
#endif
