import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var mainController: MainWindowController!
    private var openedFilesDuringLaunch = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        mainController = MainWindowController()
        buildMenuBar()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Handle CLI file arguments if launched directly
        let cliPaths = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("-") }
        let cliURLs = cliPaths
            .map { URL(fileURLWithPath: $0).standardizedFileURL }
            .filter { FileManager.default.fileExists(atPath: $0.path) }

        if !cliURLs.isEmpty {
            openedFilesDuringLaunch = true
            mainController.openFiles(urls: cliURLs)
        } else if !openedFilesDuringLaunch {
            // Brief yield so Finder's application(_:open:) arrives before creating an untitled tab
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                guard let self else { return }
                if self.mainController.store.tabs.isEmpty {
                    self.mainController.ensureAtLeastOneTab()
                }
                self.mainController.showAndFocus()
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        openedFilesDuringLaunch = true
        mainController.openFiles(urls: urls)
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        openedFilesDuringLaunch = true
        mainController.openFile(url: URL(fileURLWithPath: filename))
        mainController.showAndFocus()
        return true
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        openedFilesDuringLaunch = true
        let urls = filenames.map { URL(fileURLWithPath: $0) }
        mainController.openFiles(urls: urls)
        sender.reply(toOpenOrPrint: .success)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        mainController.ensureAtLeastOneTab()
        mainController.showAndFocus()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let hasDirty = mainController.store.tabs.contains(where: { $0.isDirty })
        if !hasDirty {
            return .terminateNow
        }
        mainController.confirmQuitIfNeeded { shouldQuit in
            sender.reply(toApplicationShouldTerminate: shouldQuit)
        }
        return .terminateLater
    }

    // MARK: - Menu Actions

    @objc private func menuNewTab() { mainController.createNewTab() }
    @objc private func menuOpen() { mainController.showOpenPanel() }
    @objc private func menuSave() { mainController.saveActiveTab(forceSaveAs: false) }
    @objc private func menuSaveAs() { mainController.saveActiveTab(forceSaveAs: true) }
    @objc private func menuReload() { mainController.reloadActiveTabFromDisk() }
    @objc private func menuImages() { mainController.authorizeImages() }
    @objc private func menuCloseTab() { mainController.closeActiveTab() }
    @objc private func menuRevealInFinder() {
        if let url = mainController.store.activeTab?.fileURL {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    @objc private func menuFind() { mainController.openFind() }
    @objc private func menuReplace() { mainController.openFind(replace: true) }
    @objc private func menuCopyMarkdown() { mainController.copyMarkdown() }
    @objc private func menuInfo() { mainController.showDocumentInfo() }
    @objc private func menuToggleRaw() { mainController.toggleRawMode() }
    @objc private func menuFontSans() { mainController.setFontFamily("sans") }
    @objc private func menuFontSerif() { mainController.setFontFamily("serif") }
    @objc private func menuZoomIn() { mainController.adjustZoom(delta: 1.5) }
    @objc private func menuZoomOut() { mainController.adjustZoom(delta: -1.5) }
    @objc private func menuZoomReset() { mainController.adjustZoom(delta: 0) }
    @objc private func menuNextTab() { mainController.selectAdjacentTab(delta: 1) }
    @objc private func menuPrevTab() { mainController.selectAdjacentTab(delta: -1) }

    @objc private func menuBold() { mainController.execFormat("bold") }
    @objc private func menuItalic() { mainController.execFormat("italic") }
    @objc private func menuStrike() { mainController.execFormat("strike") }
    @objc private func menuInlineCode() { mainController.execFormat("code") }
    @objc private func menuLink() { mainController.execFormat("link") }
    @objc private func menuH1() { mainController.execFormat("h1") }
    @objc private func menuH2() { mainController.execFormat("h2") }
    @objc private func menuH3() { mainController.execFormat("h3") }
    @objc private func menuBulletList() { mainController.execFormat("bulletList") }
    @objc private func menuOrderedList() { mainController.execFormat("orderedList") }
    @objc private func menuTaskList() { mainController.execFormat("taskList") }
    @objc private func menuBlockquote() { mainController.execFormat("blockquote") }
    @objc private func menuCodeBlock() { mainController.execFormat("codeBlock") }
    @objc private func menuInsertTable() { mainController.execFormat("table") }

    // MARK: - Native Menu Bar Construction

    private func buildMenuBar() {
        let mainMenu = NSMenu()

        // 1. Menú de MarkTilo
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Acerca de MarkTilo", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Ocultar MarkTilo", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Ocultar otros", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Mostrar todo", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Salir de MarkTilo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // 2. Archivo
        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "Archivo")
        fileMenu.addItem(makeItem("Nueva pestaña", #selector(menuNewTab), "t"))
        fileMenu.addItem(makeItem("Nuevo documento", #selector(menuNewTab), "n"))
        fileMenu.addItem(makeItem("Abrir…", #selector(menuOpen), "o"))
        fileMenu.addItem(.separator())
        fileMenu.addItem(makeItem("Guardar", #selector(menuSave), "s"))
        fileMenu.addItem(makeItem("Guardar como…", #selector(menuSaveAs), "s", [.command, .shift]))
        fileMenu.addItem(makeItem("Recargar desde disco", #selector(menuReload), "r", [.command, .shift]))
        fileMenu.addItem(makeItem("Permitir imágenes de la carpeta…", #selector(menuImages), ""))
        fileMenu.addItem(makeItem("Mostrar en Finder", #selector(menuRevealInFinder), ""))
        fileMenu.addItem(.separator())
        fileMenu.addItem(makeItem("Cerrar pestaña", #selector(menuCloseTab), "w"))
        fileItem.submenu = fileMenu
        mainMenu.addItem(fileItem)

        // 3. Edición (routed through responder chain for seamless WebView text editing)
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edición")
        editMenu.addItem(withTitle: "Deshacer", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Rehacer", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Seleccionar todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        editMenu.addItem(makeItem("Buscar…", #selector(menuFind), "f"))
        editMenu.addItem(makeItem("Buscar y reemplazar…", #selector(menuReplace), "f", [.option, .command]))
        editMenu.addItem(.separator())
        editMenu.addItem(makeItem("Copiar como Markdown", #selector(menuCopyMarkdown), "m", [.shift, .command]))
        editMenu.addItem(makeItem("Caracteres y tamaño…", #selector(menuInfo), "i", [.shift, .command]))
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        // 4. Formato
        let formatItem = NSMenuItem()
        let formatMenu = NSMenu(title: "Formato")
        formatMenu.addItem(makeItem("Negrita", #selector(menuBold), "b"))
        formatMenu.addItem(makeItem("Cursiva", #selector(menuItalic), "i"))
        formatMenu.addItem(makeItem("Tachado", #selector(menuStrike), "x", [.command, .shift]))
        formatMenu.addItem(makeItem("Código en línea", #selector(menuInlineCode), "`"))
        formatMenu.addItem(makeItem("Enlace…", #selector(menuLink), "k"))
        formatMenu.addItem(.separator())
        formatMenu.addItem(makeItem("Encabezado 1", #selector(menuH1), "1"))
        formatMenu.addItem(makeItem("Encabezado 2", #selector(menuH2), "2"))
        formatMenu.addItem(makeItem("Encabezado 3", #selector(menuH3), "3"))
        formatMenu.addItem(.separator())
        formatMenu.addItem(makeItem("Lista con viñetas", #selector(menuBulletList), "l", [.command, .shift]))
        formatMenu.addItem(makeItem("Lista numerada", #selector(menuOrderedList), "o", [.command, .shift]))
        formatMenu.addItem(makeItem("Checklist", #selector(menuTaskList), "c", [.command, .shift]))
        formatMenu.addItem(makeItem("Cita", #selector(menuBlockquote), ".", [.command, .shift]))
        formatMenu.addItem(makeItem("Bloque de código", #selector(menuCodeBlock), "k", [.command, .option]))
        formatMenu.addItem(makeItem("Insertar tabla", #selector(menuInsertTable), "t", [.command, .option]))
        formatItem.submenu = formatMenu
        mainMenu.addItem(formatItem)

        // 5. Visualización
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "Visualización")
        viewMenu.addItem(makeItem("Alternar Markdown crudo", #selector(menuToggleRaw), "/"))
        viewMenu.addItem(.separator())
        viewMenu.addItem(makeItem("Tipografía Sans", #selector(menuFontSans), ""))
        viewMenu.addItem(makeItem("Tipografía Serif", #selector(menuFontSerif), ""))
        viewMenu.addItem(.separator())
        viewMenu.addItem(makeItem("Aumentar tamaño", #selector(menuZoomIn), "="))
        viewMenu.addItem(makeItem("Reducir tamaño", #selector(menuZoomOut), "-"))
        viewMenu.addItem(makeItem("Tamaño real", #selector(menuZoomReset), "0"))
        viewMenu.addItem(.separator())
        viewMenu.addItem(makeItem("Pestaña siguiente", #selector(menuNextTab), "]", [.command, .shift]))
        viewMenu.addItem(makeItem("Pestaña anterior", #selector(menuPrevTab), "[", [.command, .shift]))
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        // 6. Ventana
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Ventana")
        windowMenu.addItem(withTitle: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)

        let helpItem = NSMenuItem()
        let helpMenu = NSMenu(title: "Ayuda")
        helpMenu.addItem(makeItem("Atajos de teclado", #selector(menuShortcuts), ""))
        helpItem.submenu = helpMenu
        mainMenu.addItem(helpItem)

        NSApp.helpMenu = helpMenu
        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    @objc private func menuShortcuts() {
        guard let window = mainController.window, let menus = NSApp.mainMenu?.items else { return }
        let alert = NSAlert()
        alert.messageText = "Atajos de teclado"
        alert.informativeText = "⌘ Comando    ⇧ Mayúsculas    ⌥ Opción"
        let scroll = NSTextView.scrollableTextView()
        scroll.frame = NSRect(x: 0, y: 0, width: 340, height: 330)
        let text = scroll.documentView as! NSTextView
        text.isEditable = false
        text.textContainerInset = NSSize(width: 8, height: 6)
        let style = NSMutableParagraphStyle()
        style.tabStops = [NSTextTab(textAlignment: .right, location: 288)]
        style.paragraphSpacing = 4
        func line(_ value: String, heading: Bool = false) {
            text.textStorage?.append(NSAttributedString(string: value + "\n", attributes: [
                .font: heading ? NSFont.boldSystemFont(ofSize: 13) : NSFont.systemFont(ofSize: 13),
                .foregroundColor: NSColor.labelColor, .paragraphStyle: style
            ]))
        }
        // Leer los atajos del menú evita mantener dos listas distintas.
        for menu in menus.compactMap(\.submenu) where menu !== NSApp.helpMenu {
            let items = menu.items.filter {
                !$0.keyEquivalent.isEmpty && !$0.isHidden && $0.keyEquivalentModifierMask.contains(.command)
            }
            guard !items.isEmpty else { continue }
            line(menu.title.isEmpty ? "MarkTilo" : menu.title, heading: true)
            for item in items {
                let flags = item.keyEquivalentModifierMask
                var keys = flags.contains(.control) ? "⌃" : ""
                if flags.contains(.option) { keys += "⌥" }
                if flags.contains(.shift) { keys += "⇧" }
                if flags.contains(.command) { keys += "⌘" }
                line(item.title + "\t" + keys + item.keyEquivalent.uppercased())
            }
            line("")
        }
        line("Durante la búsqueda", heading: true)
        line("Siguiente / anterior\t↵ / ⇧↵")
        line("Cerrar\tEsc")
        alert.accessoryView = scroll
        alert.addButton(withTitle: "Cerrar")
        alert.beginSheetModal(for: window)
    }

    private func makeItem(
        _ title: String,
        _ action: Selector,
        _ key: String,
        _ modifiers: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let equivalent = modifiers.contains(.shift) ? key.uppercased() : key
        let item = NSMenuItem(title: title, action: action, keyEquivalent: equivalent)
        item.target = self
        if !key.isEmpty {
            item.keyEquivalentModifierMask = modifiers
        }
        return item
    }
}
