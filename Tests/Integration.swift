import AppKit
import WebKit

@main @MainActor
struct Integration {
    static func check(_ ok: Bool, _ name: String) {
        print(ok ? "OK" : "FALLO", name)
        if !ok { exit(1) }
    }

    static func wait(_ done: () -> Bool) -> Bool {
        let until = Date().addingTimeInterval(10)
        while !done() && Date() < until {
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        }
        return done()
    }

    static func main() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApp.finishLaunching()
        let delegate = AppDelegate()
        delegate.applicationWillFinishLaunching(Notification(name: NSApplication.willFinishLaunchingNotification))
        let controller = delegate.mainController!
        let web = controller.window!.contentView!.subviews.compactMap { $0 as? WKWebView }.first!
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("Prueba.md")
        let initial = "# Prueba\n\n![local](foto.png)\n\n![remota](https://example.invalid/a.png)"
        try initial.write(to: url, atomically: true, encoding: .utf8)
        try Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQImWNgYGD4DwABBAEAHnOcQAAAAABJRU5ErkJggg==")!.write(to: dir.appendingPathComponent("foto.png"))
        controller.openFile(url: url)
        controller.window?.orderFront(nil)
        let tab = controller.store.activeTab!
        @discardableResult func js(_ script: String) -> String {
            var value: String?
            web.evaluateJavaScript("String(" + script + ")") { result, error in
                value = result as? String ?? String(describing: error)
            }
            _ = wait { value != nil }
            return value ?? "sin respuesta"
        }
        func save() -> Bool {
            var saved: Bool?
            controller.saveActiveTab { saved = $0 }
            _ = wait { saved != nil }
            return saved == true
        }
        let content = "window.MarkBridge.getTabContent('\(tab.id)')"
        check(!web.configuration.websiteDataStore.isPersistent, "WebKit sin almacenamiento persistente")
        check(wait { js("document.querySelector('h1')?.textContent") == "Prueba" }, "Carga de Markdown en WebKit")
        check(!tab.isDirty && js(content) == initial, "Lectura intacta")
        check(wait { js("document.querySelector('img[alt=local]')?.naturalWidth") == "1" }, "Imagen relativa")
        check(js("document.querySelector('img[alt=remota]')?.hasAttribute('src')") == "false", "Imagen remota sin petición")
        js("""
        (() => {
          window.bloqueos = new Set();
          document.addEventListener('securitypolicyviolation', e => window.bloqueos.add(e.effectiveDirective));
          new Image().src = 'https://127.0.0.1:48973/prueba.png';
          fetch('https://127.0.0.1:48973/prueba').catch(() => {});
        })()
        """)
        check(wait { js("bloqueos.has('img-src') && bloqueos.has('connect-src')") == "true" }, "WebKit bloquea imágenes y conexiones HTTPS")
        let menu = NSApp.mainMenu!.items.compactMap(\.submenu).flatMap(\.items)
        func item(_ title: String) -> NSMenuItem { menu.first { $0.title == title }! }
        func invoke(_ title: String) {
            let action = item(title)
            action.menu!.performActionForItem(at: action.menu!.index(of: action))
        }
        func sheetViews(_ view: NSView) -> [NSView] {
            [view] + view.subviews.flatMap(sheetViews)
        }
        func sheetContains(_ text: String) -> Bool {
            guard let view = controller.window?.attachedSheet?.contentView else { return false }
            return sheetViews(view).contains {
                ($0 as? NSTextField)?.stringValue.contains(text) == true ||
                ($0 as? NSTextView)?.string.contains(text) == true
            }
        }
        func closeSheet() {
            if let sheet = controller.window?.attachedSheet { controller.window?.endSheet(sheet) }
            _ = wait { controller.window?.attachedSheet == nil }
        }
        for (name, key, modifier) in [("Buscar y reemplazar…", "f", NSEvent.ModifierFlags.option),
                                       ("Copiar como Markdown", "m", .shift), ("Caracteres y tamaño…", "i", .shift)] {
            let action = item(name)
            check(action.keyEquivalent.lowercased() == key && action.keyEquivalentModifierMask == [.command, modifier], name)
        }
        invoke("Atajos de teclado")
        check(wait { sheetContains("⇧⌘M") && sheetContains("⌥⌘F") && sheetContains("⇧⌘I") }, "Ayuda incluye los tres atajos")
        let list = sheetViews(controller.window!.attachedSheet!.contentView!).compactMap { $0 as? NSTextView }.first { $0.string.contains("⇧⌘M") }!
        check(list.frame.width >= 300 && list.frame.height > 330 && list.enclosingScrollView?.hasVerticalScroller == true, "Lista de ayuda desplazable")
        closeSheet()
        let clipboard = NSPasteboard.withUniqueName()
        controller.copyMarkdown(to: clipboard)
        check(wait { clipboard.string(forType: .string) == initial }, "Copia exacta sin tocar el portapapeles general")
        check(js("document.getElementById('toast').textContent") == "Markdown copiado · \(initial.count) caracteres", "Aviso del recuento al copiar")
        invoke("Buscar…")
        check(wait { js("document.getElementById('replace-row').classList.contains('hidden')") == "true" }, "Buscar simple sin fila adicional")
        invoke("Buscar y reemplazar…")
        check(wait { js("document.getElementById('replace-row').classList.contains('hidden')") == "false" }, "Reemplazo desplegable")
        func replace(_ query: String, _ replacement: String, _ button: String) {
            js("""
            (() => {
              const field = document.getElementById('find-input');
              field.value = '\(query)';
              field.dispatchEvent(new Event('input'));
              document.getElementById('replace-input').value = '\(replacement)';
              document.getElementById('replace-\(button)').click();
            })()
            """)
        }
        check(!tab.isDirty && js(content) == initial, "Buscar y copiar no modifican el archivo")
        replace("prueba", "Hola hola hola", "one")
        check(js(content).hasPrefix("# Hola hola hola"), "Reemplazar en título")
        replace("hola", "Mar", "all")
        check(js(content).hasPrefix("# Mar Mar Mar"), "Reemplazar todo en modo visual")
        controller.toggleRawMode()
        replace("mar", "🌿á", "one")
        check(js(content).hasPrefix("# 🌿á Mar Mar"), "Reemplazar una en Markdown")
        replace("Mar", "$&", "all")
        let current = js(content)
        check(current.hasPrefix("# 🌿á $& $&"), "Reemplazar todo literal en Markdown")
        controller.copyMarkdown(to: clipboard)
        check(wait { clipboard.string(forType: .string) == current }, "Copia de cambios pendientes")
        clipboard.releaseGlobally()
        let infoKey = item("Caracteres y tamaño…")
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: infoKey.keyEquivalentModifierMask,
            timestamp: 0, windowNumber: controller.window!.windowNumber, context: nil, characters: "I",
            charactersIgnoringModifiers: "I", isARepeat: false, keyCode: 34)!
        check(NSApp.mainMenu!.performKeyEquivalent(with: event), "El teclado activa el contador")
        check(wait { sheetContains("\(current.count) caracteres") && sheetContains("\(current.utf8.count) bytes") }, "Unicode y tamaño real en UTF-8")
        closeSheet()
        replace("$&", "", "all")
        check(!js(content).contains("$&"), "Reemplazo vacío")
        js("document.querySelector('textarea').focus()")
        js("document.execCommand('undo')")
        check(js(content) == current, "Deshacer el reemplazo completo en Markdown")
        check(try String(contentsOf: url, encoding: .utf8) == initial, "Reemplazar no escribe hasta guardar")
        js("document.getElementById('find-close').click()")
        controller.toggleRawMode()
        js("window.MarkBridge.reloadTab('\(tab.id)', \(String(decoding: try JSONEncoder().encode(initial), as: UTF8.self)), true)")
        check(wait { !tab.isDirty && js(content) == initial }, "Restaurar el documento temporal")
        js("(() => {const h=document.querySelector('h1'); h.textContent='Nuevo'; h.dispatchEvent(new Event('input',{bubbles:true}))})()")
        check(wait { tab.isDirty }, "Edición visual")
        check(js(content).contains("![remota](https://example.invalid/a.png)"), "Referencia remota conservada al editar")
        controller.toggleRawMode()
        js("(() => {const t=document.querySelector('textarea');t.value='local';t.dispatchEvent(new Event('input'))})()")
        check(wait { tab.isDirty }, "Edición local")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            NSApp.abortModal()
        }
        controller.reloadActiveTabFromDisk()
        check(tab.isDirty && js(content) == "local", "Cancelar la recarga conserva las ediciones")
        try "externo".write(to: url, atomically: true, encoding: .utf8)
        check(!save(), "Bloqueo de sobrescritura externa")
        check(try String(contentsOf: url, encoding: .utf8) == "externo" && js(content) == "local", "Ambas versiones intactas")
        js("document.querySelector('#conflict-keep').click()")
        check(wait { tab.lastDiskContent == "externo" }, "Resolución explícita")
        check(save() && !tab.isDirty, "Guardado confirmado")
        check(try String(contentsOf: url, encoding: .utf8) == "local", "Contenido guardado")
        try "rápido".write(to: url, atomically: true, encoding: .utf8)
        check(wait { js(content) == "rápido" }, "Recarga externa inmediatamente después de guardar")
        js("(() => {const t=document.querySelector('textarea');t.value='';t.dispatchEvent(new Event('input'))})()")
        check(save(), "Guardado vacío intencional")
        check(try Data(contentsOf: url).isEmpty, "Archivo vacío por petición del usuario")
        try "recuperado".write(to: url, atomically: true, encoding: .utf8)
        check(wait { js(content) == "recuperado" }, "Segundo cambio externo")
        js("window.MarkBridge.closeTab('\(tab.id)')")
        check(!save(), "Sin pestaña no se guarda")
        check(try String(contentsOf: url, encoding: .utf8) == "recuperado", "Original protegido al fallar")
    }
}
