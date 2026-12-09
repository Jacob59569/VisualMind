import Foundation

/// Метаданные страницы: всё, что нужно сайдбару и вкладкам.
/// Текст страницы хранится отдельно (см. PageDocument), чтобы набор текста
/// не заставлял перерисовываться список страниц.
struct PageMeta: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var emoji: String = "📄"
    var title: String = ""
    var isFavorite: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var displayTitle: String { title.isEmpty ? "Без названия" : title }
}

/// Текст открытой страницы. Живёт, пока страница открыта во вкладке.
@Observable
final class PageDocument {
    let id: UUID
    var text: String

    init(id: UUID, text: String) {
        self.id = id
        self.text = text
    }
}

enum SampleData {
    static let pages: [(PageMeta, String)] = [
        (PageMeta(emoji: "👋", title: "Добро пожаловать", isFavorite: true),
         """
         Это ваша первая страница.

         • Нажмите на эмодзи сверху, чтобы поменять его
         • Кликните по заголовку, чтобы переименовать страницу
         • Пишите текст прямо здесь — всё сохраняется само
         • ⌘N создаёт новую страницу в новой вкладке
         • Страницы из сайдбара открываются во вкладках, как в браузере
         • Звёздочка в шапке добавляет страницу в «Избранное»
         """),
        (PageMeta(emoji: "💫", title: "Идеи", isFavorite: true), "Свободные заметки…"),
        (PageMeta(emoji: "🛒", title: "Список покупок"), "Молоко\nХлеб\nЯблоки")
    ]
}
