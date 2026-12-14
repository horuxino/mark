import AppKit
import WebKit

final class EditorWebView: WKWebView {
    var onDropMarkdownFiles: (([URL]) -> Void)?

    private static let supportedExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let urls = extractMarkdownURLs(from: sender)
        return urls.isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = extractMarkdownURLs(from: sender)
        guard !urls.isEmpty else { return false }
        onDropMarkdownFiles?(urls)
        return true
    }

    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        super.willOpenMenu(menu, with: event)
        // Strip browser-specific "Reload" item for native editor feel
        for item in menu.items {
            let id = item.identifier?.rawValue ?? ""
            if id == "WKMenuItemIdentifierReload" || item.title.lowercased() == "reload" || item.title.lowercased() == "recargar" {
                menu.removeItem(item)
            }
        }
    }

    private func extractMarkdownURLs(from sender: NSDraggingInfo) -> [URL] {
        guard let objects = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] else {
            return []
        }
        return objects.filter { url in
            Self.supportedExtensions.contains(url.pathExtension.lowercased())
        }
    }
}
