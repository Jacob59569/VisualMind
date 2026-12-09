import Foundation

struct EmojiGroup: Identifiable {
    let name: String
    let emojis: [String]
    var id: String { name }
    init(_ name: String, _ emojis: [String]) { self.name = name; self.emojis = emojis }
}

enum EmojiCatalog {
    static let groups: [EmojiGroup] = [
        EmojiGroup("Частые", ["📄","📝","📌","⭐️","🔥","💡","✅","📚","🎯","🚀","💫","🍀","🌍","❤️","🎉","📅"]),
        EmojiGroup("Смайлы", ["😀","😃","😄","😁","😊","😍","🥰","😎","🤓","🤔","😴","🥳","😇","🤩","😌","🙃"]),
        EmojiGroup("Природа", ["🌸","🌻","🌲","🌵","🍁","🌈","☀️","🌙","⭐️","❄️","🌊","🐶","🐱","🦊","🐼","🦋"]),
        EmojiGroup("Еда", ["🍎","🍋","🍓","🥑","🍕","🍔","🍣","🍰","🍩","☕️","🍵","🥐","🍫","🍿","🥗","🍜"]),
        EmojiGroup("Предметы", ["💻","📱","⌚️","📷","🎧","🎮","🎲","🎰","🎨","🎵","✏️","📦","🔑","🧠","💰","🏠"]),
        EmojiGroup("Символы", ["✨","⚡️","💎","🔔","🏆","🎁","🧩","⚙️","🔒","📈","📊","🗂️","🗒️","📎","🧭","♾️"])
    ]

    static var all: [String] { groups.flatMap { $0.emojis } }
}
