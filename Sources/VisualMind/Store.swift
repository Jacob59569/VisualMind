import Foundation
import Observation

/// Хранилище страниц: каждая страница — файл ~/Documents/VisualMind/<id>.json
@Observable
final class NoteStore {
    private(set) var pages: [NotePage] = []
    var selection: NotePage.ID?
    var searchText: String = ""

    let folder: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        folder = docs.appendingPathComponent("VisualMind", isDirectory: true)
        load()
    }

    // MARK: Списки для сайдбара

    private var filtered: [NotePage] {
        let q = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        let sorted = pages.sorted { $0.createdAt < $1.createdAt }
        guard !q.isEmpty else { return sorted }
        return sorted.filter {
            $0.displayTitle.lowercased().contains(q) || $0.body.lowercased().contains(q)
        }
    }

    var favorites: [NotePage] { filtered.filter { $0.isFavorite } }
    var privatePages: [NotePage] { filtered.filter { !$0.isFavorite } }

    var selectedPage: NotePage? {
        guard let id = selection else { return nil }
        return pages.first { $0.id == id }
    }

    // MARK: Действия

    @discardableResult
    func createPage() -> NotePage {
        let page = NotePage(emoji: EmojiCatalog.all.randomElement() ?? "📄")
        pages.append(page)
        save(page)
        selection = page.id
        searchText = ""
        return page
    }

    func update(_ page: NotePage) {
        guard let i = pages.firstIndex(where: { $0.id == page.id }) else { return }
        guard pages[i] != page else { return }
        var p = page
        p.updatedAt = Date()
        pages[i] = p
        save(p)
    }

    func toggleFavorite(_ id: NotePage.ID) {
        guard var p = pages.first(where: { $0.id == id }) else { return }
        p.isFavorite.toggle()
        update(p)
    }

    func delete(_ id: NotePage.ID) {
        pages.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: fileURL(id))
        if selection == id { selection = pages.first?.id }
    }

    // MARK: Файлы

    private func fileURL(_ id: UUID) -> URL {
        folder.appendingPathComponent("\(id.uuidString).json")
    }

    private func load() {
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let files = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        pages = files
            .filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(NotePage.self, from: Data(contentsOf: $0)) }

        if pages.isEmpty {
            // Первый запуск — несколько примеров
            for (i, sample) in SampleData.pages.enumerated() {
                var p = sample
                p.createdAt = Date().addingTimeInterval(Double(i))
                pages.append(p)
                save(p)
            }
        }
        selection = pages.sorted { $0.createdAt < $1.createdAt }.first?.id
    }

    private func save(_ page: NotePage) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(page) else { return }
        try? data.write(to: fileURL(page.id), options: .atomic)
    }
}
