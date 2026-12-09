import SwiftUI
import AppKit

struct PageView: View {
    @Environment(NoteStore.self) private var store
    let page: NotePage

    @State private var title: String
    @State private var text: String
    @State private var showEmojiPicker = false
    @FocusState private var titleFocused: Bool

    init(page: NotePage) {
        self.page = page
        _title = State(initialValue: page.title)
        _text = State(initialValue: page.body)
    }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Rectangle().fill(Theme.divider).frame(height: 1)
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Эмодзи страницы
                    Button { showEmojiPicker = true } label: {
                        Text(page.emoji).font(.system(size: 72))
                    }
                    .buttonStyle(.plain)
                    .help("Сменить эмодзи")
                    .popover(isPresented: $showEmojiPicker, arrowEdge: .bottom) {
                        EmojiPicker { emoji in
                            mutate { $0.emoji = emoji }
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
                    GrowingTextEditor(text: $text, placeholder: "Начните писать…")
                }
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 60)
                .padding(.bottom, 120)
            }
            .overlay(alignment: .trailing) { OutlineMarks(text: text).padding(.trailing, 22) }
        }
        .background(Theme.pageBG)
        .onAppear { if page.title.isEmpty { titleFocused = true } }
        .onChange(of: title) { _, newValue in mutate { $0.title = newValue } }
        .onChange(of: text) { _, newValue in mutate { $0.body = newValue } }
    }

    /// Изменить страницу, взяв её свежую версию из хранилища
    private func mutate(_ change: (inout NotePage) -> Void) {
        guard var p = store.pages.first(where: { $0.id == page.id }) else { return }
        change(&p)
        store.update(p)
    }

    // MARK: Части

    private var tabBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                Text(page.emoji).font(.system(size: 13))
                Text(page.displayTitle).font(.system(size: 13))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(width: 240, height: 38)
            .background(Theme.pageBG)
            .overlay(alignment: .leading) { Rectangle().fill(Theme.divider).frame(width: 1) }
            .overlay(alignment: .trailing) { Rectangle().fill(Theme.divider).frame(width: 1) }
            IconButton(symbol: "plus", help: "Новая страница (⌘N)") { store.createPage() }
            Spacer()
        }
        .padding(.leading, 14)
        .frame(height: 38)
        .background(Theme.sidebarBG)
    }

    private var header: some View {
        HStack(spacing: 16) {
            HStack(spacing: 6) {
                Text(page.emoji).font(.system(size: 13))
                Text(page.displayTitle).font(.system(size: 13.5))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
            }
            Spacer()
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                Text("Изменено \(Self.relative(page.updatedAt))")
                    .font(.system(size: 13)).foregroundStyle(Theme.textTertiary)
            }
            ShareLink(item: "\(page.emoji) \(page.displayTitle)\n\n\(page.body)") {
                HStack(spacing: 5) {
                    Image(systemName: "globe").font(.system(size: 12))
                    Text("Поделиться").font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(Theme.textPrimary)
            }
            .buttonStyle(.plain)
            IconButton(symbol: "doc.on.doc", help: "Скопировать текст") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(page.body, forType: .string)
            }
            Button { store.toggleFavorite(page.id) } label: {
                Image(systemName: page.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 13))
                    .foregroundStyle(page.isFavorite ? Theme.accent : Theme.textSecondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(page.isFavorite ? "Убрать из избранного" : "В избранное")
            Menu {
                Button("Сменить эмодзи") { showEmojiPicker = true }
                Button("Показать файлы в Finder") { NSWorkspace.shared.open(store.folder) }
                Divider()
                Button("Удалить страницу", role: .destructive) { store.delete(page.id) }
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
    let text: String
    private var count: Int {
        min(20, text.split(separator: "\n", omittingEmptySubsequences: true).count)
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
