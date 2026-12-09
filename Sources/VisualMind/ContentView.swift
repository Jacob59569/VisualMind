import SwiftUI

struct ContentView: View {
    @Environment(NoteStore.self) private var store

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .frame(width: 260)
            Rectangle().fill(Theme.divider).frame(width: 1)
            VStack(spacing: 0) {
                TabBarView()
                Rectangle().fill(Theme.divider).frame(height: 1)
                if let id = store.activeTab, let meta = store.meta(id) {
                    PageView(meta: meta, document: store.document(id))
                        .id(id)
                } else {
                    EmptyStateView()
                }
            }
        }
        .background(Theme.pageBG)
        .ignoresSafeArea()
    }
}

private struct EmptyStateView: View {
    @Environment(NoteStore.self) private var store
    var body: some View {
        VStack(spacing: 14) {
            Text("🗒️").font(.system(size: 56))
            Text("Нет открытых вкладок")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("Выберите страницу слева или создайте новую")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)
            Button("Новая страница") { store.createPage() }
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.pageBG)
    }
}
