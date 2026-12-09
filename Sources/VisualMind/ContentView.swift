import SwiftUI

struct ContentView: View {
    @Environment(NoteStore.self) private var store

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .frame(width: 260)
            Rectangle().fill(Theme.divider).frame(width: 1)
            if let page = store.selectedPage {
                PageView(page: page)
                    .id(page.id)
            } else {
                EmptyStateView()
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
            Text("Нет открытой страницы")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Button("Создать страницу") { store.createPage() }
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.pageBG)
    }
}
