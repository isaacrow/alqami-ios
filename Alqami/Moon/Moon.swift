import Foundation
import SwiftUI

/// Moon (mooon.site), the BIBFRAME library catalogue Alqami recalls book records from, read-only, as Alqami 8 does
/// (src/moon/moonApi.ts). The key is Moon's public client key, which only reads published records.
nonisolated enum MoonAPI {
    static let base = URL(string: "https://gfbagczwhvxxstbfrfhu.supabase.co/functions/v1/make-server-49c0e13c")!
    static let publicKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdmYmFnY3p3aHZ4eHN0YmZyZmh1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA3ODg4OTksImV4cCI6MjA4NjM2NDg5OX0.Hrib4UwwVvCu0o7K51UAICoSmd2J-0XlkLegdkIqLJk"
    static let site = URL(string: "https://mooon.site")!

    static func search(_ query: String, limit: Int = 30) async throws -> [MoonBook] {
        var components = URLComponents(url: base.appending(path: "records/search"), resolvingAgainstBaseURL: false)!
        components.queryItems = [.init(name: "view", value: "published"), .init(name: "q", value: String(query.prefix(200))),
                                 .init(name: "limit", value: String(limit))]
        let json = try await get(components.url!)
        return ((json["records"] as? [[String: Any]]) ?? []).compactMap(MoonBook.init)
    }

    static func record(_ id: String) async throws -> MoonBook? {
        let url = base.appending(path: "records/\(id)").appending(queryItems: [.init(name: "view", value: "published")])
        return MoonBook(try await get(url))
    }

    /// The published record for a book's ISBN (from its barcode), if Moon has one.
    static func book(isbn: String) async throws -> MoonBook? {
        let found = try await search(isbn, limit: 5)
        return found.first { $0.isbns.contains(isbn) } ?? found.first
    }

    private static func get(_ url: URL) async throws -> [String: Any] {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("Bearer \(publicKey)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw URLError(.badServerResponse) }
        return json
    }

    /// ISBN-10 or ISBN-13 (as on a book's EAN-13 barcode) to ISBN-13, or nil.
    static func isbn13(_ text: String) -> String? {
        let digits = text.uppercased().filter { $0.isNumber || $0 == "X" }
        if digits.count == 13, digits.hasPrefix("978") || digits.hasPrefix("979") { return digits }
        guard digits.count == 10 else { return nil }
        let core = "978" + digits.prefix(9)
        let sum = core.enumerated().reduce(0) { $0 + (Int(String($1.element)) ?? 0) * ($1.offset % 2 == 0 ? 1 : 3) }
        return core + String((10 - sum % 10) % 10)
    }
}

/// A Moon record, read from its JSON-LD graph (BIBFRAME Work and Instance).
nonisolated struct MoonBook: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let responsibility: String?
    let publication: String?
    let extent: String?
    let summary: String?
    let subjects: [String]
    let language: String?
    let isbns: [String]
    let cover: URL?

    var pageURL: URL { MoonAPI.site.appending(queryItems: [.init(name: "work", value: id)]) }

    init?(_ json: [String: Any]) {
        guard let id = json["id"] as? String else { return nil }
        let graph = ((json["document"] as? [String: Any])?["@graph"] as? [[String: Any]]) ?? []
        func isType(_ node: [String: Any], _ type: String) -> Bool {
            if let one = node["@type"] as? String { return one == type }
            return (node["@type"] as? [String])?.contains(type) ?? false
        }
        func labels(_ value: Any?) -> [String] {
            switch value {
            case let text as String: [text]
            case let node as [String: Any]:
                [node["rdfs:label"], node["bf:mainTitle"], node["rdf:value"]].compactMap { $0 as? String }.prefix(1).map { $0 }
            case let list as [Any]: list.flatMap { labels($0) }
            default: []
            }
        }
        let instance = graph.first { isType($0, "bf:Instance") } ?? [:]
        let work = graph.first { isType($0, "bf:Work") } ?? [:]
        self.id = id
        title = (json["title"] as? String) ?? labels(instance["bf:title"]).first ?? id
        responsibility = labels(instance["bf:responsibilityStatement"]).first
        publication = labels(instance["bf:provisionActivityStatement"]).first
        extent = labels(instance["bf:extent"]).first
        summary = labels(work["bf:summary"]).first ?? labels(instance["bf:summary"]).first
        subjects = Array(labels(work["bf:subject"]).prefix(8))
        language = labels(work["bf:language"]).first
        isbns = ((instance["bf:identifiedBy"] as? [[String: Any]]) ?? []).filter { isType($0, "bf:Isbn") }
            .compactMap { $0["rdf:value"] as? String }.compactMap(MoonAPI.isbn13)
        cover = (json["coverUrl"] as? String).flatMap { URL(string: $0) }
    }
}

/// The library: search Moon's published books.
struct MoonLibraryView: View {
    @Environment(AppSettings.self) private var settings
    @State private var query = ""
    @State private var books: [MoonBook] = []
    @State private var loading = false
    @State private var failed = false

    var body: some View {
        List(books) { book in
            NavigationLink { MoonBookView(book: book) } label: { MoonBookRow(book: book) }
        }
        .overlay {
            if loading { ProgressView() }
            else if failed { ContentUnavailableView(settings.t("تعذّر الوصول إلى «قمر»", "Couldn't reach Moon"), systemImage: "wifi.slash") }
            else if books.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .searchable(text: $query, prompt: settings.t("عنوان، مؤلف، موضوع، ردمك", "Title, author, subject, ISBN"))
        .navigationTitle(settings.t("المكتبة · قمر", "Library · Moon"))
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(350)) // wait for the visitor to stop typing
            guard !Task.isCancelled else { return }
            loading = true
            defer { loading = false }
            do {
                books = try await MoonAPI.search(query.isEmpty ? "*" : query)
                failed = false
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}

private struct MoonBookRow: View {
    let book: MoonBook

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            RemoteImage(url: book.cover).frame(width: 48, height: 68).clipShape(.rect(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title).font(.body.weight(.medium)).lineLimit(2)
                if let responsibility = book.responsibility { Text(responsibility).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                if let publication = book.publication { Text(publication).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
    }
}

/// One book's record.
struct MoonBookView: View {
    let book: MoonBook
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                HStack(alignment: .top, spacing: Theme.Spacing.l) {
                    RemoteImage(url: book.cover, contentMode: .fit)
                        .frame(width: 120, height: 170)
                        .clipShape(.rect(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(book.title).font(.title2.weight(.bold))
                        if let responsibility = book.responsibility { Text(responsibility).foregroundStyle(.secondary) }
                    }
                }
                if let summary = book.summary { Text(summary) }
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    row(settings.t("النشر", "Published"), book.publication)
                    row(settings.t("الوصف المادي", "Extent"), book.extent)
                    row(settings.t("اللغة", "Language"), book.language)
                    row(settings.t("ردمك", "ISBN"), book.isbns.first)
                    if !book.subjects.isEmpty { row(settings.t("الموضوعات", "Subjects"), book.subjects.joined(separator: " · ")) }
                }
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card, in: .rect(cornerRadius: Theme.cornerRadius))
                Link(destination: book.pageURL) {
                    Label(settings.t("السجل الكامل في «قمر»", "Full record on Moon"), systemImage: "link")
                }
                .font(.footnote)
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String?) -> some View {
        if let value, !value.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(.footnote).foregroundStyle(.secondary).frame(width: 100, alignment: .leading)
                Text(value).font(.footnote)
            }
        }
    }
}

/// Opens a Moon record by id (from a scanned book barcode).
struct MoonRecordLoader: View {
    let id: String
    @Environment(AppSettings.self) private var settings
    @State private var book: MoonBook?
    @State private var failed = false

    var body: some View {
        Group {
            if let book { MoonBookView(book: book) }
            else if failed { ContentUnavailableView(settings.t("لم يُعثر على الكتاب في «قمر»", "This book isn't in Moon"), systemImage: "books.vertical") }
            else { ProgressView() }
        }
        .task {
            do {
                book = try await MoonAPI.record(id)
                failed = book == nil
            } catch {
                failed = true
            }
        }
    }
}
