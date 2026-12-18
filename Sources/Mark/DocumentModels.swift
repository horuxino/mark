import Foundation

@MainActor
final class TabDocument {
    let id: String
    var fileURL: URL?
    var isDirty: Bool = false
    var isRawMode: Bool = false

    var initialContent: String
    var lastDiskContent: String
    var isSaving = false
    var watcher: FileWatcher?

    init(id: String = UUID().uuidString, fileURL: URL? = nil, content: String = "") {
        self.id = id
        self.fileURL = fileURL?.standardizedFileURL
        self.initialContent = content
        self.lastDiskContent = content
    }

    var title: String {
        fileURL?.lastPathComponent ?? "Sin título"
    }

    var isCleanEmptyUntitled: Bool {
        fileURL == nil && !isDirty && initialContent.isEmpty
    }

    func stopWatching() {
        watcher?.stop()
        watcher = nil
    }
}

@MainActor
final class TabStore {
    var tabs: [TabDocument] = []
    var activeTabId: String?
    var fontFamily: String

    init() {
        self.fontFamily = UserDefaults.standard.string(forKey: "MarkTiloFontFamily") ?? "sans"
    }

    var activeTab: TabDocument? {
        guard let activeTabId else { return nil }
        return tabs.first(where: { $0.id == activeTabId })
    }

    func tab(for id: String) -> TabDocument? {
        tabs.first(where: { $0.id == id })
    }

    func tab(for url: URL) -> TabDocument? {
        let target = url.standardizedFileURL
        return tabs.first(where: { $0.fileURL?.standardizedFileURL == target })
    }

    func setFontFamily(_ family: String) {
        fontFamily = family
        UserDefaults.standard.set(family, forKey: "MarkTiloFontFamily")
    }
}
