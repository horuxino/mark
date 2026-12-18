import AppKit
import Foundation
import UniformTypeIdentifiers

let appURL = URL(fileURLWithPath: "/Applications/MarkTilo.app")
guard FileManager.default.fileExists(atPath: appURL.path) else {
    fputs("Error: /Applications/MarkTilo.app not found\n", stderr)
    exit(1)
}

var types: [UTType] = []
if let md = UTType("net.daringfireball.markdown") {
    types.append(md)
}
for ext in ["md", "markdown", "mdown", "mkd"] {
    if let t = UTType(filenameExtension: ext), !types.contains(t) {
        types.append(t)
    }
}

var hadError = false
for type in types {
    var done = false
    NSWorkspace.shared.setDefaultApplication(at: appURL, toOpen: type) { error in
        if let error {
            fputs("Failed for \(type.identifier): \(error.localizedDescription)\n", stderr)
            hadError = true
        } else {
            print("Default for \(type.identifier) -> \(appURL.path)")
        }
        done = true
    }
    let deadline = Date().addingTimeInterval(5)
    while !done && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
}

exit(hadError ? 1 : 0)
