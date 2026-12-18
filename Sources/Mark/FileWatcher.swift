import Foundation

final class FileWatcher {
    private let url: URL
    private let onChange: @Sendable () -> Void
    private let queue = DispatchQueue(label: "app.markeditor.marktilo.filewatcher", qos: .utility)

    private var source: DispatchSourceFileSystemObject?
    private var fileDescriptor: CInt = -1
    private var debounceWorkItem: DispatchWorkItem?
    private var isStopped = false

    init(url: URL, onChange: @escaping @Sendable () -> Void) {
        self.url = url.standardizedFileURL
        self.onChange = onChange
        queue.async { [weak self] in
            self?.arm()
        }
    }

    deinit {
        stop()
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.isStopped = true
            self.debounceWorkItem?.cancel()
            self.debounceWorkItem = nil
            self.teardownSource()
        }
    }

    private func teardownSource() {
        if let src = source {
            src.cancel()
            source = nil
        } else if fileDescriptor >= 0 {
            close(fileDescriptor)
            fileDescriptor = -1
        }
    }

    private func arm() {
        guard !isStopped else { return }
        teardownSource()

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else {
            // File may be mid-atomic-rename; retry briefly
            queue.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.arm()
            }
            return
        }

        self.fileDescriptor = fd
        let mask: DispatchSource.FileSystemEvent = [.write, .rename, .delete, .extend, .attrib]
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: mask,
            queue: queue
        )

        src.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            let flags = src.data
            let needsRearm = flags.contains(.rename) || flags.contains(.delete)
            self.scheduleNotification(rearm: needsRearm)
        }

        src.setCancelHandler { [weak self] in
            if fd >= 0 {
                close(fd)
            }
            if let self, self.fileDescriptor == fd {
                self.fileDescriptor = -1
            }
        }

        self.source = src
        src.resume()
    }

    private func scheduleNotification(rearm: Bool) {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isStopped else { return }
            if rearm {
                self.arm()
            }
            self.onChange()
        }
        debounceWorkItem = work
        queue.asyncAfter(deadline: .now() + 0.16, execute: work)
    }
}
