import AppKit
import SwiftUI

struct SidebarView: View {
    @Environment(NoteStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Ряд под «светофором» окна
            HStack(spacing: 14) {
                Spacer()
                IconButton(symbol: "folder", help: "Показать файлы в Finder") {
                    NSWorkspace.shared.open(store.folder)
                }
                IconButton(symbol: "square.and.pencil", help: "Новая страница (⌘N)") {
                    store.createPage()
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 38)

            SearchField(text: Binding(get: { store.searchText }, set: { store.setSearch($0) }))
                .padding(.horizontal, 10)
                .padding(.top, 6)

            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "house.fill").font(.system(size: 12))
                    Text("Главная").font(.system(size: 13, weight: .medium))
                }
                .padding(.horizontal, 9).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(Theme.selected))
                Spacer()
            }
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.top, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    if !store.favorites.isEmpty {
                        SectionHeader(title: "Избранное")
                        ForEach(store.favorites) { PageRow(page: $0) }
                    }

                    SectionHeader(title: "Личное")
                    ForEach(store.privatePages) { PageRow(page: $0) }

                    if !store.searchText.isEmpty && store.favorites.isEmpty && store.privatePages.isEmpty {
                        Text("Ничего не найдено")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                    }

                    NewPageRow()
                }
                .padding(.horizontal, 6)
            }

            Spacer(minLength: 0)

            Rectangle().fill(Theme.divider).frame(height: 1)

            HStack(spacing: 8) {
                Text("V")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 22, height: 22)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Theme.selected))
                Text("Моё пространство")
                    .font(.system(size: 13.5, weight: .medium))
                    .lineLimit(1)
                Spacer()
                Text("\(store.metas.count) стр.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
            }
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
        .background(Theme.sidebarBG)
    }
}

private struct SearchField: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 12))
                .foregroundStyle(Theme.textTertiary)
            TextField("Поиск", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
            if text.isEmpty {
                Text("⌘K")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Theme.selected))
            } else {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Theme.searchBG)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.divider))
        )
        .background {
            // Невидимая кнопка для сочетания ⌘K
            Button("") { focused = true }
                .keyboardShortcut("k", modifiers: .command)
                .opacity(0)
        }
    }
}

private struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.textTertiary)
            .padding(.horizontal, 10)
            .padding(.top, 18).padding(.bottom, 6)
    }
}

private struct PageRow: View {
    @Environment(NoteStore.self) private var store
    let page: PageMeta
    @State private var hovering = false

    private var isSelected: Bool { store.activeTab == page.id }

    var body: some View {
        HStack(spacing: 10) {
            Text(page.emoji).font(.system(size: 15)).frame(width: 20)
            Text(page.displayTitle)
                .font(.system(size: 13.5, weight: isSelected ? .medium : .regular))
                .foregroundStyle(page.title.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isSelected ? Theme.selected : (hovering ? Theme.hover : .clear))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { store.open(page.id) }
        .contextMenu {
            Button("Открыть во вкладке") { store.open(page.id) }
            Button(page.isFavorite ? "Убрать из избранного" : "Добавить в избранное") {
                store.toggleFavorite(page.id)
            }
            Divider()
            Button("Удалить", role: .destructive) { store.delete(page.id) }
        }
    }
}

private struct NewPageRow: View {
    @Environment(NoteStore.self) private var store
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus").font(.system(size: 12)).frame(width: 20)
            Text("Новая страница").font(.system(size: 13.5))
            Spacer()
        }
        .foregroundStyle(Theme.textSecondary)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 7).fill(hovering ? Theme.hover : .clear))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { store.createPage() }
        .padding(.top, 4)
    }
}

struct IconButton: View {
    let symbol: String
    var help: String = ""
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
