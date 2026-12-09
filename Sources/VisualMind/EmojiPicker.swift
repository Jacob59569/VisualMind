import SwiftUI

/// Поповер выбора эмодзи для страницы
struct EmojiPicker: View {
    var onPick: (String) -> Void
    @State private var custom = ""

    private let columns = Array(repeating: GridItem(.fixed(32), spacing: 4), count: 8)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Эмодзи").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button("Случайный") { onPick(EmojiCatalog.all.randomElement() ?? "📄") }
                    .buttonStyle(.borderless)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(EmojiCatalog.groups) { group in
                        Text(group.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(group.emojis, id: \.self) { e in
                                EmojiCell(emoji: e) { onPick(e) }
                            }
                        }
                    }
                }
            }
            .frame(height: 260)

            HStack {
                TextField("Вставьте любой эмодзи", text: $custom)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(applyCustom)
                Button("OK", action: applyCustom)
            }
            Text("Все эмодзи: ⌃⌘Пробел в поле выше")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(14)
        .frame(width: 310)
    }

    private func applyCustom() {
        guard let first = custom.trimmingCharacters(in: .whitespaces).first else { return }
        onPick(String(first))
        custom = ""
    }
}

private struct EmojiCell: View {
    let emoji: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Text(emoji)
            .font(.system(size: 20))
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: 6).fill(hovering ? Theme.selected : .clear))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .onTapGesture(perform: action)
    }
}
