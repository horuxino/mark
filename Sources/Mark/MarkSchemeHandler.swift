import Foundation
import UniformTypeIdentifiers
import WebKit

final class MarkSchemeHandler: NSObject, WKURLSchemeHandler {
    private let editorRootURL: URL
    private let resolveBaseDirectory: (String) -> URL?

    private static let allowedImageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "avif", "bmp", "tiff", "tif", "heic", "ico", "svg"
    ]
    private static let maxLocalImageBytes: Int64 = 50 * 1024 * 1024 // 50 MB

    private static let appCSP = [
        "default-src 'self' mark-app:",
        "script-src 'self' mark-app:",
        "style-src 'self' mark-app: 'unsafe-inline'",
        "img-src 'self' mark-app: data:",
        "font-src 'self' data:",
        "connect-src 'none'",
        "object-src 'none'",
        "frame-src 'none'",
        "base-uri 'none'",
        "form-action 'none'"
    ].joined(separator: "; ")

    init(editorRootURL: URL, resolveBaseDirectory: @escaping (String) -> URL?) {
        self.editorRootURL = editorRootURL.resolvingSymlinksInPath().standardizedFileURL
        self.resolveBaseDirectory = resolveBaseDirectory
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            respondError(urlSchemeTask, status: 400)
            return
        }

        if url.host == "app" {
            serveBundleAsset(url: url, task: urlSchemeTask)
        } else if url.host == "local" {
            serveLocalImage(url: url, task: urlSchemeTask)
        } else {
            respondError(urlSchemeTask, status: 404)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        // Synchronous local reads finish immediately
    }

    private func serveBundleAsset(url: URL, task: WKURLSchemeTask) {
        var relPath = url.path
        if relPath.isEmpty || relPath == "/" {
            relPath = "/index.html"
        }
        let cleanRel = relPath.hasPrefix("/") ? String(relPath.dropFirst()) : relPath
        let candidate = editorRootURL.appendingPathComponent(cleanRel).resolvingSymlinksInPath().standardizedFileURL

        let rootPrefix = editorRootURL.path.hasSuffix("/") ? editorRootURL.path : editorRootURL.path + "/"
        guard candidate.path.hasPrefix(rootPrefix),
              let data = try? Data(contentsOf: candidate) else {
            respondError(task, status: 404)
            return
        }

        let isHTML = candidate.pathExtension.lowercased() == "html"
        let extraHeaders = isHTML ? ["Content-Security-Policy": Self.appCSP] : [:]
        respondData(task, url: url, data: data, mimeType: mimeType(for: candidate), extraHeaders: extraHeaders)
    }

    private func serveLocalImage(url: URL, task: WKURLSchemeTask) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems,
              let rawPath = items.first(where: { $0.name == "path" })?.value,
              !rawPath.isEmpty else {
            respondError(task, status: 400)
            return
        }

        let tabId = items.first(where: { $0.name == "tab" })?.value ?? ""
        let decodedPath = rawPath.removingPercentEncoding ?? rawPath

        // Security: only resolve relative image paths inside the document's own directory.
        // Reject absolute paths, home-relative paths, file:// URLs, and NUL bytes.
        guard !decodedPath.contains("\0"),
              !decodedPath.hasPrefix("/"),
              !decodedPath.split(separator: "/").contains(".."),
              !decodedPath.hasPrefix("~"),
              !decodedPath.lowercased().hasPrefix("file:"),
              let baseDir = resolveBaseDirectory(tabId)?.resolvingSymlinksInPath().standardizedFileURL else {
            respondError(task, status: 403)
            return
        }

        let candidate = baseDir.appendingPathComponent(decodedPath).resolvingSymlinksInPath().standardizedFileURL
        let basePrefix = baseDir.path.hasSuffix("/") ? baseDir.path : baseDir.path + "/"

        // Prevent path traversal (../ or symlink escape) outside the document directory
        guard candidate.path.hasPrefix(basePrefix) else {
            respondError(task, status: 403)
            return
        }

        // Only serve safe image formats
        let ext = candidate.pathExtension.lowercased()
        guard Self.allowedImageExtensions.contains(ext) else {
            respondError(task, status: 403)
            return
        }

        // Verify regular file and enforce size cap
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: candidate.path),
              (attrs[.type] as? FileAttributeType) == .typeRegular,
              let fileSize = attrs[.size] as? Int64,
              fileSize <= Self.maxLocalImageBytes,
              let data = try? Data(contentsOf: candidate) else {
            respondError(task, status: 404)
            return
        }

        let extraHeaders = [
            "Content-Security-Policy": "default-src 'none'; sandbox"
        ]
        respondData(task, url: url, data: data, mimeType: mimeType(for: candidate), extraHeaders: extraHeaders)
    }

    private func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs": return "application/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "svg": return "image/svg+xml"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "avif": return "image/avif"
        case "bmp": return "image/bmp"
        case "tiff", "tif": return "image/tiff"
        case "heic": return "image/heic"
        case "ico": return "image/x-icon"
        default:
            if let utType = UTType(filenameExtension: url.pathExtension),
               let mime = utType.preferredMIMEType {
                return mime
            }
            return "application/octet-stream"
        }
    }

    private func respondData(
        _ task: WKURLSchemeTask,
        url: URL,
        data: Data,
        mimeType: String,
        extraHeaders: [String: String] = [:]
    ) {
        var headers = [
            "Content-Type": mimeType,
            "Content-Length": "\(data.count)",
            "Cache-Control": "no-store",
            "X-Content-Type-Options": "nosniff"
        ]
        for (k, v) in extraHeaders {
            headers[k] = v
        }
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) else {
            respondError(task, status: 500)
            return
        }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    private func respondError(_ task: WKURLSchemeTask, status: Int) {
        let url = task.request.url ?? URL(string: "mark-app://app/")!
        let response = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: [
                "Content-Type": "text/plain",
                "X-Content-Type-Options": "nosniff"
            ]
        )!
        task.didReceive(response)
        task.didReceive(Data())
        task.didFinish()
    }
}
