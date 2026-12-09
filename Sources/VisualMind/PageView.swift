import SwiftUI
import AppKit

struct PageView: View {
    @Environment(NoteStore.self) private var store
    let meta: PageMeta
    let document: PageDocument

    @State private var title: String
    @State private var showEmojiPicker = false
    @FocusState private var titleFocused: Bool

    init(meta: PageMeta, document: PageDocument) {
        self.meta = meta
        self.document = document
        _title = State(initialValue: meta.title)
    }

    private var text: Binding<String> {
        Binding(get: { document.text }, set: { store.setText(meta.id, $0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Эмодзи страницы
                    Button { showEmojiPicker = true } label: {
                        Text(meta.emoji).font(.system(size: 72))
                    }
                    .buttonStyle(.plain)
                    .help("Сменить эмодзи")
                    .popover(isPresented: $showEmojiPicker, arrowEdge: .bottom) {
                        EmojiPicker { emoji in
                            store.update(meta.id) { $0.emoji = emoji }
                            showEmojiPicker = false
                        }
                    }
                    .padding(.top, 60)

                    // Заголовок
                    TextField("Без названия", text: $title, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .focused($titleFocused)
                        .onSubmit { titleFocused = false }
                        .padding(.top, 20)
                        .padding(.bottom, 28)

                    // Текст
                    GrowingTextEditor(text: text, placeholder: "Начните писать…")
                }
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 60)
                .padding(.bottom, 120)
            }
            .overlay(alignment: .trailing) { OutlineMarks(document: document).padding(.trailing, 22) }
        }
        .background(Theme.pageBG)
        .onAppear { if meta.title.isEmpty { titleFocused = true } }
        .onChange(of: title) { _, newValue in store.update(meta.id) { $0.title = newValue } }
    }

    // MARK: Части

    private var header: some View {
        HStack(spacing: 16) {
            HStack(spacing: 6) {
                Text(meta.emoji).font(.system(size: 13))
                Text(meta.displayTitle).font(.system(size: 13.5))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
            }
            Spacer()
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                Text("Изменено \(Self.relative(meta.updatedAt))")
                    .font(.system(size: 13)).foregroundStyle(Theme.textTertiary)
            }
            ShareCopyButtons(meta: meta, document: document)
            Button { store.toggleFavorite(meta.id) } label: {
                Image(systemName: meta.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 13))
                    .foregroundStyle(meta.isFavorite ? Theme.accent : Theme.textSecondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(meta.isFavorite ? "Убрать из избранного" : "В избранное")
            Menu {
                Button("Сменить эмодзи") { showEmojiPicker = true }
                Button("Показать файлы в Finder") { NSWorkspace.shared.open(store.folder) }
                Divider()
                Button("Удалить страницу", role: .destructive) { store.delete(meta.id) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 18)
        .frame(height: 44)
    }

    private static func relative(_ date: Date) -> String {
        if Date().timeIntervalSince(date) < 60 { return "только что" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: Date())
    }
}

/// Многострочный редактор, который растёт по высоте вместе с текстом
private struct GrowingTextEditor: View {
    @Binding var text: String
    let placeholder: String

    private let font = Font.system(size: 16)

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Невидимый текст задаёт высоту
            Text(text + "\n ")
                .font(font)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(0)

            TextEditor(text: $text)
                .font(font)
                .foregroundStyle(Theme.textPrimary)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .background(Color.clear)

            if text.isEmpty {
                Text(placeholder)
                    .font(font)
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 5)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// Мини-оглавление справа: по штриху на каждый абзац
private struct OutlineMarks: View {
    let document: PageDocument
    private var count: Int {
        min(20, document.text.split(separator: "\n", omittingEmptySubsequences: true).count)
    }
    var body: some View {
        VStack(alignment: .trailing, spacing: 9) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(Color.black.opacity(0.15))
                    .frame(width: i % 4 == 3 ? 10 : 18, height: 2)
            }
        }
    }
}

/// Отдельная вьюха: только она перерисовывается при наборе текста, а не вся шапка
private struct ShareCopyButtons: View {
    let meta: PageMeta
    let document: PageDocument

    var body: some View {
        HStack(spacing: 16) {
            ShareLink(item: "\(meta.emoji) \(meta.displayTitle)\n\n\(document.text)") {
                HStack(spacing: 5) {
                    Image(systemName: "globe").font(.system(size: 12))
                    Text("Поделиться").font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(Theme.textPrimary)
            }
            .buttonStyle(.plain)
            IconButton(symbol: "doc.on.doc", help: "Скопировать текст") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(document.text, forType: .string)
            }
        }
    }
}
