import Foundation

/// Одна страница-заметка. Хранится как отдельный JSON-файл.
struct NotePage: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var emoji: String = "📄"
    var title: String = ""
    var body: String = ""
    var isFavorite: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var displayTitle: String { title.isEmpty ? "Без названия" : title }
}

enum SampleData {
    static let pages: [NotePage] = [
        NotePage(emoji: "👋", title: "Добро пожаловать",
                 body: """
                 Это ваша первая страница.

                 • Нажмите на эмодзи сверху, чтобы поменять его
                 • Кликните по заголовку, чтобы переименовать страницу
                 • Пишите текст прямо здесь — всё сохраняется само
                 • ⌘N создаёт новую страницу
                 • Звёздочка в шапке добавляет страницу в «Избранное»
                 """,
                 isFavorite: true),
        NotePage(emoji: "💫", title: "Идеи", body: "Свободные заметки…", isFavorite: true),
        NotePage(emoji: "🛒", title: "Список покупок", body: "Молоко\nХлеб\nЯблоки")
    ]
}
