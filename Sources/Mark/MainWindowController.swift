import AppKit
import UniformTypeIdentifiers
import WebKit

@MainActor
final class MainWindowController: NSWindowController, NSWindowDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    let store = TabStore()
    private var tabBarView: TabBarView!
    private var webView: EditorWebView!
    private var isWebReady = false
    private var pendingJSQueue: [String] = []
    private var schemeHandler: MarkSchemeHandler?

    init() {
        let rect = NSRect(x: 0, y: 0, width: 920, height: 740)
        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Mark"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 520, height: 380)
        window.center()
        window.setFrameAutosaveName("MarkMainWindow")
        window.isReleasedWhenClosed = false

        super.init(window: window)
        window.delegate = self

        setupContentViews()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    private func setupContentViews() {
        guard let window else { return }

        let rootView = NSView()
        rootView.wantsLayer = true
        window.contentView = rootView

        // 1. Native SwiftUI Editorial Tab Bar (40pt height)
        let actions = TabBarActions(
            selectTab: { [weak self] id in self?.selectTab(id: id) },
            closeTab: { [weak self] id in self?.closeTab(id: id) },
            closeOtherTabs: { [weak self] id in self?.closeOtherTabs(except: id) },
            newTab: { [weak self] in self?.createNewTab() },
            toggleRaw: { [weak self] in self?.toggleRawMode() },
            toggleFont: { [weak self] in self?.toggleFontFamily() },
            revealInFinder: { tab in
                if let url = tab.fileURL {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            },
            copyPath: { tab in
                if let path = tab.fileURL?.path {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(path, forType: .string)
                }
            }
        )

        let tabBar = TabBarView(actions: actions)
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        self.tabBarView = tabBar

        // 2. WKWebView hosting the local TipTap editorial engine
        let config = WKWebViewConfiguration()
        let contentController = WKUserContentController()
        contentController.add(self, name: "markBridge")
        config.userContentController = contentController
        #if DEBUG
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        #endif

        let editorDir = resolveEditorDirectory()
        let handler = MarkSchemeHandler(editorRootURL: editorDir) { [weak self] tabId in
            MainActor.assumeIsolated {
                self?.store.tab(for: tabId)?.fileURL?.deletingLastPathComponent()
            }
        }
        self.schemeHandler = handler
        config.setURLSchemeHandler(handler, forURLScheme: "mark-app")

        let webView = EditorWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
        webView.onDropMarkdownFiles = { [weak self] urls in
            self?.openFiles(urls: urls)
        }
        self.webView = webView

        rootView.addSubview(tabBar)
        rootView.addSubview(webView)

        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: rootView.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 40),

            webView.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: rootView.bottomAnchor)
        ])

        let indexURL = URL(string: "mark-app://app/index.html")!
        webView.load(URLRequest(url: indexURL))
    }

    private func resolveEditorDirectory() -> URL {
        if let bundleRes = Bundle.main.resourceURL?.appendingPathComponent("editor"),
           FileManager.default.fileExists(atPath: bundleRes.appendingPathComponent("index.html").path) {
            return bundleRes
        }
        // Fallback for local `swift run` development
        let devURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("web/dist")
        return devURL
    }

    func showAndFocus() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Tab Lifecycle

    func ensureAtLeastOneTab() {
        if store.tabs.isEmpty {
            createNewTab()
        }
    }

    @discardableResult
    func createNewTab() -> TabDocument {
        let tab = TabDocument(fileURL: nil, content: "")
        store.tabs.append(tab)
        store.activeTabId = tab.id
        sendOpenTabToJS(tab: tab, activate: true)
        refreshChrome()
        showAndFocus()
        return tab
    }

    func openFiles(urls: [URL]) {
        guard !urls.isEmpty else { return }
        for url in urls {
            openFile(url: url)
        }
        showAndFocus()
    }

    func openFile(url: URL) {
        let standardized = url.standardizedFileURL

        // Focus existing tab if already open
        if let existing = store.tab(for: standardized) {
            selectTab(id: existing.id)
            showAndFocus()
            return
        }

        guard let content = readTextFile(at: standardized) else {
            presentErrorAlert(
                title: "No se pudo abrir «\(standardized.lastPathComponent)»",
                message: "Comprueba que el archivo existe y tiene permisos de lectura."
            )
            return
        }

        // Replace solitary clean empty untitled tab automatically
        if store.tabs.count == 1, let only = store.tabs.first, only.isCleanEmptyUntitled {
            closeTabSilently(id: only.id)
        }

        let tab = TabDocument(fileURL: standardized, content: content)
        store.tabs.append(tab)
        store.activeTabId = tab.id
        attachWatcher(to: tab)
        sendOpenTabToJS(tab: tab, activate: true)
        NSDocumentController.shared.noteNewRecentDocumentURL(standardized)
        updateWindowTitle()
    }

    func selectTab(id: String) {
        guard store.tab(for: id) != nil else { return }
        store.activeTabId = id
        evalJS("window.MarkBridge.activateTab(\(jsString(id)));")
        updateWindowTitle()
    }

    func selectAdjacentTab(delta: Int) {
        guard store.tabs.count > 1,
              let activeId = store.activeTabId,
              let idx = store.tabs.firstIndex(where: { $0.id == activeId }) else { return }
        let nextIdx = (idx + delta + store.tabs.count) % store.tabs.count
        selectTab(id: store.tabs[nextIdx].id)
    }

    func closeActiveTab() {
        guard let activeId = store.activeTabId else {
            window?.orderOut(nil)
            return
        }
        closeTab(id: activeId)
    }

    func closeTab(id: String) {
        guard let tab = store.tab(for: id) else { return }
        if !tab.isDirty {
            closeTabSilently(id: id)
            if store.tabs.isEmpty {
                window?.orderOut(nil)
            }
            return
        }

        selectTab(id: id)
        confirmSaveBeforeClosing(tab: tab) { [weak self] shouldClose in
            guard let self, shouldClose else { return }
            self.closeTabSilently(id: id)
            if self.store.tabs.isEmpty {
                self.window?.orderOut(nil)
            }
        }
    }

    func closeOtherTabs(except keepId: String) {
        let others = store.tabs.filter { $0.id != keepId }
        for tab in others where !tab.isDirty {
            closeTabSilently(id: tab.id)
        }
        // Prompt sequentially for any remaining dirty tabs
        if let dirtyTab = store.tabs.first(where: { $0.id != keepId && $0.isDirty }) {
            closeTab(id: dirtyTab.id)
        }
    }

    private func closeTabSilently(id: String) {
        guard let idx = store.tabs.firstIndex(where: { $0.id == id }) else { return }
        let removed = store.tabs.remove(at: idx)
        removed.stopWatching()
        evalJS("window.MarkBridge.closeTab(\(jsString(id)));")

        if store.activeTabId == id {
            if store.tabs.isEmpty {
                store.activeTabId = nil
            } else {
                let nextIdx = min(idx, store.tabs.count - 1)
                let nextTab = store.tabs[nextIdx]
                store.activeTabId = nextTab.id
                evalJS("window.MarkBridge.activateTab(\(jsString(nextTab.id)));")
            }
        }
        updateWindowTitle()
    }

    // MARK: - Open / Save Panels

    func showOpenPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        var types: [UTType] = []
        if let md = UTType("net.daringfireball.markdown") {
            types.append(md)
        }
        for ext in ["md", "markdown", "mdown", "mkd"] {
            if let t = UTType(filenameExtension: ext), !types.contains(t) {
                types.append(t)
            }
        }
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            self?.openFiles(urls: panel.urls)
        }
    }

    func saveActiveTab(forceSaveAs: Bool = false, completion: ((Bool) -> Void)? = nil) {
        guard let tab = store.activeTab else {
            completion?(false)
            return
        }
        saveTab(tab, forceSaveAs: forceSaveAs, completion: completion)
    }

    func saveTab(_ tab: TabDocument, forceSaveAs: Bool = false, completion: ((Bool) -> Void)? = nil) {
        fetchMarkdownContent(for: tab.id) { [weak self] content in
            guard let self else {
                completion?(false)
                return
            }

            if let targetURL = tab.fileURL, !forceSaveAs {
                let ok = self.write(content: content, to: targetURL, for: tab)
                completion?(ok)
                return
            }

            let panel = NSSavePanel()
            panel.nameFieldStringValue = tab.fileURL?.lastPathComponent ?? "Sin título.md"
            if let md = UTType("net.daringfireball.markdown") ?? UTType(filenameExtension: "md") {
                panel.allowedContentTypes = [md]
            }
            panel.canCreateDirectories = true
            panel.begin { [weak self] response in
                guard let self, response == .OK, let chosenURL = panel.url else {
                    completion?(false)
                    return
                }
                let ok = self.write(content: content, to: chosenURL, for: tab)
                completion?(ok)
            }
        }
    }

    private func write(content: String, to url: URL, for tab: TabDocument) -> Bool {
        let standardized = url.standardizedFileURL
        let previousURL = tab.fileURL
        tab.lastSavedAt = Date()
        tab.lastDiskContent = content

        do {
            try content.write(to: standardized, atomically: true, encoding: .utf8)
            tab.fileURL = standardized
            tab.isDirty = false
            if previousURL != standardized {
                attachWatcher(to: tab)
                NSDocumentController.shared.noteNewRecentDocumentURL(standardized)
            }
            evalJS("window.MarkBridge.markSaved(\(jsString(tab.id)));")
            refreshChrome()
            return true
        } catch {
            presentErrorAlert(
                title: "No se pudo guardar «\(standardized.lastPathComponent)»",
                message: error.localizedDescription
            )
            return false
        }
    }

    func reloadActiveTabFromDisk() {
        guard let tab = store.activeTab, let url = tab.fileURL else { return }
        guard let content = readTextFile(at: url) else { return }
        tab.lastDiskContent = content
        tab.isDirty = false
        refreshChrome()
        evalJS("window.MarkBridge.reloadTab(\(jsString(tab.id)), \(jsString(content)), true);")
    }

    // MARK: - File Watcher (Live Auto-Reload)

    private func attachWatcher(to tab: TabDocument) {
        tab.stopWatching()
        guard let url = tab.fileURL else { return }
        let tabId = tab.id
        tab.watcher = FileWatcher(url: url) { [weak self] in
            Task { @MainActor [weak self] in
                self?.handleExternalFileChange(tabId: tabId)
            }
        }
    }

    private func handleExternalFileChange(tabId: String) {
        guard let tab = store.tab(for: tabId), let url = tab.fileURL else { return }

        // Ignore our own save event within short window
        if let savedAt = tab.lastSavedAt, Date().timeIntervalSince(savedAt) < 0.8 {
            return
        }

        guard let diskContent = readTextFile(at: url) else { return }
        guard diskContent != tab.lastDiskContent else { return }
        tab.lastDiskContent = diskContent

        if !tab.isDirty {
            evalJS("window.MarkBridge.reloadTab(\(jsString(tab.id)), \(jsString(diskContent)), true);")
        } else {
            evalJS("window.MarkBridge.showConflict(\(jsString(tab.id)), \(jsString(diskContent)));")
        }
    }

    // MARK: - View & Format Actions

    func toggleRawMode() {
        evalJS("window.MarkBridge.toggleRawMode();")
    }

    func toggleFontFamily() {
        let next = store.fontFamily == "serif" ? "sans" : "serif"
        setFontFamily(next)
    }

    func setFontFamily(_ family: String) {
        store.setFontFamily(family)
        refreshChrome()
        evalJS("window.MarkBridge.setFontFamily(\(jsString(family)));")
    }

    func adjustZoom(delta: Double) {
        evalJS("window.MarkBridge.setZoom(\(delta));")
    }

    func openFind() {
        evalJS("window.MarkBridge.openFind();")
    }

    func execFormat(_ action: String) {
        evalJS("window.MarkBridge.execFormat(\(jsString(action)));")
    }

    // MARK: - Termination / Close Confirmation

    func confirmQuitIfNeeded(reply: @escaping (Bool) -> Void) {
        let dirtyTabs = store.tabs.filter { $0.isDirty }
        guard let firstDirty = dirtyTabs.first else {
            reply(true)
            return
        }
        showAndFocus()
        selectTab(id: firstDirty.id)
        confirmSaveBeforeClosing(tab: firstDirty) { [weak self] canProceed in
            guard let self else {
                reply(false)
                return
            }
            if !canProceed {
                reply(false)
                return
            }
            self.closeTabSilently(id: firstDirty.id)
            self.confirmQuitIfNeeded(reply: reply)
        }
    }

    private func confirmSaveBeforeClosing(tab: TabDocument, completion: @escaping (Bool) -> Void) {
        guard let window else {
            completion(true)
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "¿Quieres guardar los cambios realizados en «\(tab.title)»?"
        alert.informativeText = "Si no guardas, se perderán tus cambios."
        alert.addButton(withTitle: "Guardar")
        alert.addButton(withTitle: "No guardar")
        alert.addButton(withTitle: "Cancelar")

        alert.beginSheetModal(for: window) { [weak self] response in
            switch response {
            case .alertFirstButtonReturn:
                self?.saveTab(tab, forceSaveAs: false) { saved in
                    completion(saved)
                }
            case .alertSecondButtonReturn:
                completion(true)
            default:
                completion(false)
            }
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        let dirtyTabs = store.tabs.filter { $0.isDirty }
        if dirtyTabs.isEmpty {
            let ids = store.tabs.map(\.id)
            for tab in store.tabs {
                tab.stopWatching()
            }
            store.tabs.removeAll()
            store.activeTabId = nil
            for id in ids {
                evalJS("window.MarkBridge.closeTab(\(jsString(id)));")
            }
            refreshChrome()
            sender.orderOut(nil)
            return false
        }

        if let first = dirtyTabs.first {
            selectTab(id: first.id)
            confirmSaveBeforeClosing(tab: first) { [weak self] shouldClose in
                guard let self, shouldClose else { return }
                self.closeTabSilently(id: first.id)
                if self.store.tabs.allSatisfy({ !$0.isDirty }) {
                    let ids = self.store.tabs.map(\.id)
                    for tab in self.store.tabs { tab.stopWatching() }
                    self.store.tabs.removeAll()
                    self.store.activeTabId = nil
                    for id in ids {
                        self.evalJS("window.MarkBridge.closeTab(\(self.jsString(id)));")
                    }
                    self.refreshChrome()
                    sender.orderOut(nil)
                }
            }
        }
        return false
    }

    // MARK: - JS Bridge

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "markBridge",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            return
        }

        switch type {
        case "ready":
            isWebReady = true
            evalJS("window.MarkBridge.setFontFamily(\(jsString(store.fontFamily)));")
            let queued = pendingJSQueue
            pendingJSQueue.removeAll()
            for script in queued {
                webView.evaluateJavaScript(script, completionHandler: nil)
            }

        case "dirtyChanged":
            if let tabId = body["tabId"] as? String,
               let dirty = body["isDirty"] as? Bool,
               let tab = store.tab(for: tabId) {
                tab.isDirty = dirty
                refreshChrome()
            }

        case "rawModeChanged":
            if let tabId = body["tabId"] as? String,
               let isRaw = body["isRaw"] as? Bool,
               let tab = store.tab(for: tabId) {
                tab.isRawMode = isRaw
                refreshChrome()
            }

        case "openExternalURL":
            if let raw = body["url"] as? String, let url = URL(string: raw) {
                openSafeExternalURL(url)
            }

        case "copyText":
            if let text = body["text"] as? String {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }

        default:
            break
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url, url.scheme == "mark-app" {
            decisionHandler(.allow)
            return
        }
        if navigationAction.navigationType == .linkActivated,
           let url = navigationAction.request.url {
            openSafeExternalURL(url)
        }
        decisionHandler(.cancel)
    }

    private func openSafeExternalURL(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" || scheme == "mailto" else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func sendOpenTabToJS(tab: TabDocument, activate: Bool) {
        let payload: [String: Any] = [
            "id": tab.id,
            "content": tab.initialContent,
            "activate": activate
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }
        evalJS("window.MarkBridge.openTab(\(json));")
    }

    private func fetchMarkdownContent(for tabId: String, completion: @escaping (String) -> Void) {
        let script = "window.MarkBridge.getTabContent(\(jsString(tabId)));"
        webView.evaluateJavaScript(script) { result, _ in
            let text = result as? String ?? ""
            completion(text)
        }
    }

    private func evalJS(_ script: String) {
        if isWebReady {
            webView.evaluateJavaScript(script, completionHandler: nil)
        } else {
            pendingJSQueue.append(script)
        }
    }

    private func jsString(_ str: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [str]),
              let arr = String(data: data, encoding: .utf8) else {
            return "\"\""
        }
        return String(arr.dropFirst().dropLast())
    }

    private func readTextFile(at url: URL) -> String? {
        if let utf8 = try? String(contentsOf: url, encoding: .utf8) {
            return utf8
        }
        if let latin1 = try? String(contentsOf: url, encoding: .isoLatin1) {
            return latin1
        }
        return nil
    }

    private func updateWindowTitle() {
        refreshChrome()
    }

    private func refreshChrome() {
        window?.title = store.activeTab?.title ?? "Mark"
        tabBarView?.update(store: store)
    }

    private func presentErrorAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "Aceptar")
        if let window {
            alert.beginSheetModal(for: window, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }
}
