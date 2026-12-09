import UniformTypeIdentifiers
import SwiftUI

/// Вкладки открытых страниц, как в браузере
struct TabBarView: View {
    @Environment(NoteStore.self) private var store
    @State private var dragging: UUID?

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(store.tabs, id: \.self) { id in
                        if let meta = store.meta(id) {
                            TabItem(meta: meta, isActive: store.activeTab == id)
                                .onDrag {
                                    dragging = id
                                    return NSItemProvider(object: id.uuidString as NSString)
                                }
                                .onDrop(of: [.text], delegate: TabDropDelegate(target: id, dragging: $dragging, store: store))
                        }
                    }
                }
            }
            IconButton(symbol: "plus", help: "Новая страница (⌘N)") { store.createPage() }
                .padding(.horizontal, 10)
            Spacer(minLength: 0)
        }
        .frame(height: 38)
        .background(Theme.sidebarBG)
    }
}

private struct TabItem: View {
    @Environment(NoteStore.self) private var store
    let meta: PageMeta
    let isActive: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 7) {
            Text(meta.emoji).font(.system(size: 13))
            Text(meta.displayTitle)
                .font(.system(size: 13))
                .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button { store.closeTab(meta.id) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 16, height: 16)
                    .background(RoundedRectangle(cornerRadius: 4).fill(hovering ? Theme.hover : .clear))
            }
            .buttonStyle(.plain)
            .opacity(isActive || hovering ? 1 : 0)
            .help("Закрыть вкладку")
        }
        .padding(.leading, 12).padding(.trailing, 8)
        .frame(minWidth: 120, idealWidth: 200, maxWidth: 220, minHeight: 38, maxHeight: 38)
        .fixedSize(horizontal: true, vertical: false)
        .background(isActive ? Theme.pageBG : (hovering ? Theme.hover : .clear))
        .overlay(alignment: .trailing) { Rectangle().fill(Theme.divider).frame(width: 1) }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { store.activate(meta.id) }
        .contextMenu {
            Button("Закрыть вкладку") { store.closeTab(meta.id) }
            Button("Закрыть другие вкладки") { store.closeOtherTabs(meta.id) }
        }
    }
}

private struct TabDropDelegate: DropDelegate {
    let target: UUID
    @Binding var dragging: UUID?
    let store: NoteStore

    func dropEntered(info: DropInfo) {
        guard let d = dragging, d != target else { return }
        withAnimation(.easeOut(duration: 0.15)) { store.moveTab(d, before: target) }
    }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool { dragging = nil; return true }
}
