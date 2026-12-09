import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Нужно, чтобы окно открывалось при запуске через `swift run`
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct VisualMindApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var store = NoteStore()

    var body: some Scene {
        WindowGroup("VisualMind") {
            ContentView()
                .environment(store)
                .preferredColorScheme(.light)
                .frame(minWidth: 900, minHeight: 560)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1300, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Новая страница") { store.createPage() }
                    .keyboardShortcut("n", modifiers: .command)
            }
            CommandMenu("Вкладки") {
                Button("Следующая вкладка") { store.selectNextTab(1) }
                    .keyboardShortcut("]", modifiers: [.command, .shift])
                Button("Предыдущая вкладка") { store.selectNextTab(-1) }
                    .keyboardShortcut("[", modifiers: [.command, .shift])
                Divider()
                Button("Закрыть вкладку") {
                    if let id = store.activeTab { store.closeTab(id) }
                }
                .keyboardShortcut("w", modifiers: [.command, .option])
            }
            CommandMenu("Страница") {
                Button("В избранное / убрать") {
                    if let id = store.activeTab { store.toggleFavorite(id) }
                }
                .keyboardShortcut("d", modifiers: .command)
                Button("Показать файлы в Finder") {
                    NSWorkspace.shared.open(store.folder)
                }
                Divider()
                Button("Удалить страницу") {
                    if let id = store.activeTab { store.delete(id) }
                }
                .keyboardShortcut(.delete, modifiers: .command)
            }
        }
    }
}
