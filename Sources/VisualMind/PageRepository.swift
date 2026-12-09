import Foundation

/// Работа с диском. Структура папки:
///
///     ~/Documents/VisualMind/
///         index.json          — список страниц: эмодзи, заголовок, избранное, даты
///         pages/<id>.md       — текст каждой страницы, обычный Markdown/текст
///
/// Все записи идут в фоновой последовательной очереди и атомарно
/// (сначала во временный файл, потом замена), поэтому интерфейс не тормозит,
/// а файл не повредится, если приложение закроется посреди записи.
final class PageRepository {
    let root: URL
    private let pagesDir: URL
    private let indexURL: URL
    private let queue = DispatchQueue(label: "VisualMind.io", qos: .utility)
    private let fm = FileManager.default

    private struct IndexFile: Codable {
        var version = 1
        var pages: [PageMeta]
    }

    init() {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("VisualMind", isDirectory: true)
        pagesDir = root.appendingPathComponent("pages", isDirectory: true)
        indexURL = root.appendingPathComponent("index.json")
        try? fm.createDirectory(at: pagesDir, withIntermediateDirectories: true)
    }

    // MARK: Чтение

    func loadIndex() -> [PageMeta] {
        if let data = try? Data(contentsOf: indexURL),
           let index = try? Self.decoder.decode(IndexFile.self, from: data) {
            return index.pages
        }
        // Индекса нет или он повреждён — пробуем восстановить
        let migrated = migrateLegacyJSON()
        if !migrated.isEmpty { return migrated }
        return recoverFromPageFiles()
    }

    func loadBody(_ id: UUID) -> String {
        (try? String(contentsOf: bodyURL(id), encoding: .utf8)) ?? ""
    }

    /// Поиск по текстам страниц (в фоне). Возвращает id подходящих страниц.
    func searchBodies(ids: [UUID], query: String, completion: @escaping (Set<UUID>) -> Void) {
        queue.async { [self] in
            var found = Set<UUID>()
            for id in ids {
                if let text = try? String(contentsOf: bodyURL(id), encoding: .utf8),
                   text.localizedCaseInsensitiveContains(query) {
                    found.insert(id)
                }
            }
            DispatchQueue.main.async { completion(found) }
        }
    }

    // MARK: Запись

    func saveIndex(_ pages: [PageMeta]) {
        let snapshot = IndexFile(pages: pages)
        queue.async { [self] in
            guard let data = try? Self.encoder.encode(snapshot) else { return }
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    func saveBody(_ id: UUID, _ text: String) {
        queue.async { [self] in
            try? text.write(to: bodyURL(id), atomically: true, encoding: .utf8)
        }
    }

    func deleteBody(_ id: UUID) {
        queue.async { [self] in try? fm.removeItem(at: bodyURL(id)) }
    }

    /// Дождаться, пока все записи дойдут до диска.
    func waitForWrites() { queue.sync {} }

    // MARK: Вспомогательное

    private func bodyURL(_ id: UUID) -> URL {
        pagesDir.appendingPathComponent("\(id.uuidString).md")
    }

    /// Первая версия хранила каждую страницу целиком в <id>.json — переносим.
    private func migrateLegacyJSON() -> [PageMeta] {
        struct Legacy: Codable {
            var id: UUID; var emoji: String; var title: String; var body: String
            var isFavorite: Bool; var createdAt: Date; var updatedAt: Date
        }
        let files = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var metas: [PageMeta] = []
        for url in files where url.pathExtension == "json" && url != indexURL {
            guard let data = try? Data(contentsOf: url),
                  let old = try? Self.decoder.decode(Legacy.self, from: data) else { continue }
            try? old.body.write(to: bodyURL(old.id), atomically: true, encoding: .utf8)
            metas.append(PageMeta(id: old.id, emoji: old.emoji, title: old.title,
                                  isFavorite: old.isFavorite,
                                  createdAt: old.createdAt, updatedAt: old.updatedAt))
            try? fm.removeItem(at: url)
        }
        return metas
    }

    /// Если index.json пропал, но тексты на месте — не теряем страницы.
    private func recoverFromPageFiles() -> [PageMeta] {
        let files = (try? fm.contentsOfDirectory(at: pagesDir,
                        includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey])) ?? []
        return files.compactMap { url in
            guard url.pathExtension == "md",
                  let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent) else { return nil }
            let values = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
            let firstLine = loadBody(id).split(separator: "\n").first.map(String.init) ?? ""
            return PageMeta(id: id, emoji: "📄", title: String(firstLine.prefix(60)),
                            createdAt: values?.creationDate ?? Date(),
                            updatedAt: values?.contentModificationDate ?? Date())
        }
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
