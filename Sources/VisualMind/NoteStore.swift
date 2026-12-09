import Foundation
import AppKit
import Observation

/// Состояние приложения: список страниц, открытые вкладки, поиск.
@Observable
final class NoteStore {
    /// Метаданные всех страниц по id
    private(set) var metas: [UUID: PageMeta] = [:]
    /// Открытые вкладки по порядку
    private(set) var tabs: [UUID] = []
    private(set) var activeTab: UUID?

    private(set) var searchText: String = ""
    private(set) var bodyMatches: Set<UUID> = []

    @ObservationIgnored let repo = PageRepository()
    @ObservationIgnored private var documents: [UUID: PageDocument] = [:]
    @ObservationIgnored private var bodySavers: [UUID: Debouncer] = [:]
    @ObservationIgnored private let indexSaver = Debouncer(delay: 0.5)
    @ObservationIgnored private let searchDebouncer = Debouncer(delay: 0.2)
    @ObservationIgnored private var terminateObserver: NSObjectProtocol?

    var folder: URL { repo.root }

    init() {
        let loaded = repo.loadIndex()
        if loaded.isEmpty {
            for (i, sample) in SampleData.pages.enumerated() {
                var meta = sample.0
                meta.createdAt = Date().addingTimeInterval(Double(i))
                metas[meta.id] = meta
                repo.saveBody(meta.id, sample.1)
            }
        } else {
            metas = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
        }
        repo.saveIndex(Array(metas.values))
        restoreTabs()

        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.flush() }
    }

    // MARK: Списки для сайдбара

    private var visible: [PageMeta] {
        let sorted = metas.values.sorted { $0.createdAt < $1.createdAt }
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return sorted }
        return sorted.filter { $0.title.localizedCaseInsensitiveContains(q) || bodyMatches.contains($0.id) }
    }

    var favorites: [PageMeta] { visible.filter(\.isFavorite) }
    var privatePages: [PageMeta] { visible.filter { !$0.isFavorite } }

    func meta(_ id: UUID) -> PageMeta? { metas[id] }

    // MARK: Вкладки

    /// Открыть страницу: если уже открыта — переключиться, иначе новая вкладка справа от текущей.
    func open(_ id: UUID) {
        guard metas[id] != nil else { return }
        if !tabs.contains(id) {
            let at = activeTab.flatMap { tabs.firstIndex(of: $0) }.map { $0 + 1 } ?? tabs.count
            tabs.insert(id, at: at)
        }
        activeTab = id
        persistTabs()
    }

    func activate(_ id: UUID) {
        guard tabs.contains(id) else { return }
        activeTab = id
        persistTabs()
    }

    func closeTab(_ id: UUID) {
        guard let i = tabs.firstIndex(of: id) else { return }
        saveBodyNow(id)
        tabs.remove(at: i)
        documents[id] = nil
        bodySavers[id] = nil
        if activeTab == id {
            activeTab = tabs.isEmpty ? nil : tabs[min(i, tabs.count - 1)]
        }
        persistTabs()
    }

    func closeOtherTabs(_ id: UUID) {
        for other in tabs where other != id { closeTab(other) }
    }

    func selectNextTab(_ step: Int) {
        guard let current = activeTab, let i = tabs.firstIndex(of: current), !tabs.isEmpty else { return }
        activate(tabs[(i + step + tabs.count) % tabs.count])
    }

    func moveTab(_ id: UUID, before target: UUID) {
        guard id != target, let from = tabs.firstIndex(of: id) else { return }
        tabs.remove(at: from)
        let to = tabs.firstIndex(of: target) ?? tabs.count
        tabs.insert(id, at: to)
        persistTabs()
    }

    // MARK: Документы

    /// Текст страницы: читается с диска только при первом открытии.
    func document(_ id: UUID) -> PageDocument {
        if let doc = documents[id] { return doc }
        let doc = PageDocument(id: id, text: repo.loadBody(id))
        documents[id] = doc
        return doc
    }

    func setText(_ id: UUID, _ text: String) {
        let doc = document(id)
        guard doc.text != text else { return }
        doc.text = text
        let saver = bodySavers[id] ?? Debouncer(delay: 0.6)
        bodySavers[id] = saver
        saver.schedule { [weak self] in self?.saveBodyNow(id) }
    }

    private func saveBodyNow(_ id: UUID) {
        bodySavers[id]?.cancel()
        guard let doc = documents[id] else { return }
        repo.saveBody(id, doc.text)
        touch(id)
    }

    // MARK: Изменение страниц

    @discardableResult
    func createPage() -> UUID {
        let meta = PageMeta(emoji: EmojiCatalog.all.randomElement() ?? "📄")
        metas[meta.id] = meta
        documents[meta.id] = PageDocument(id: meta.id, text: "")
        repo.saveBody(meta.id, "")
        scheduleIndexSave()
        setSearch("")
        open(meta.id)
        return meta.id
    }

    func update(_ id: UUID, _ change: (inout PageMeta) -> Void) {
        guard var m = metas[id] else { return }
        let before = m
        change(&m)
        guard m != before else { return }
        m.updatedAt = Date()
        metas[id] = m
        scheduleIndexSave()
    }

    func toggleFavorite(_ id: UUID) { update(id) { $0.isFavorite.toggle() } }

    func delete(_ id: UUID) {
        if tabs.contains(id) { closeTab(id) }
        metas[id] = nil
        documents[id] = nil
        repo.deleteBody(id)
        scheduleIndexSave()
    }

    private func touch(_ id: UUID) {
        guard metas[id] != nil else { return }
        metas[id]?.updatedAt = Date()
        scheduleIndexSave()
    }

    // MARK: Сохранение

    private func scheduleIndexSave() {
        indexSaver.schedule { [weak self] in
            guard let self else { return }
            self.repo.saveIndex(Array(self.metas.values))
        }
    }

    /// Сбросить всё на диск (при выходе из приложения).
    func flush() {
        for id in documents.keys { saveBodyNow(id) }
        indexSaver.cancel()
        repo.saveIndex(Array(metas.values))
        persistTabs()
        repo.waitForWrites()
    }

    private func persistTabs() {
        let d = UserDefaults.standard
        d.set(tabs.map(\.uuidString), forKey: "openTabs")
        d.set(activeTab?.uuidString, forKey: "activeTab")
    }

    private func restoreTabs() {
        let d = UserDefaults.standard
        let saved = (d.stringArray(forKey: "openTabs") ?? []).compactMap(UUID.init(uuidString:))
        tabs = saved.filter { metas[$0] != nil }
        if let a = d.string(forKey: "activeTab").flatMap(UUID.init(uuidString:)), tabs.contains(a) {
            activeTab = a
        } else {
            activeTab = tabs.first
        }
        if tabs.isEmpty, let first = metas.values.min(by: { $0.createdAt < $1.createdAt }) {
            open(first.id)
        }
    }

    // MARK: Поиск

    func setSearch(_ text: String) {
        guard text != searchText else { return }
        searchText = text
        runSearch()
    }

    private func runSearch() {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { bodyMatches = []; return }
        searchDebouncer.schedule { [weak self] in
            guard let self else { return }
            // Несохранённый текст открытых вкладок проверяем в памяти
            let open = Set(self.documents.keys)
            let inMemory = Set(self.documents.values.filter { $0.text.localizedCaseInsensitiveContains(q) }.map(\.id))
            let onDisk = self.metas.keys.filter { !open.contains($0) }
            self.repo.searchBodies(ids: onDisk, query: q) { [weak self] found in
                guard let self, self.searchText.trimmingCharacters(in: .whitespaces) == q else { return }
                self.bodyMatches = found.union(inMemory)
            }
        }
    }
}
