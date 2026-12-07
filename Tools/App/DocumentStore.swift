import Foundation
import ToolsCore
import Observation

/// The one in-memory copy of the tools document that the Window and the Quick Panel both render.
/// Every change goes through ToolsCore's coordinated `Store.update`, and the data file's folder
/// is watched so changes made by the MCP server show up without a restart.
@MainActor @Observable
final class DocumentStore {
    private(set) var document = ToolsDocument()
    /// The last load or save failure, shown to the user.
    var error: String?
    /// The Doc open in the Docs tab; the Quick Panel sets it to open a Doc in the Window.
    var selectedDoc: UUID?

    let store: Store
    @ObservationIgnored private var watcher: DispatchSourceFileSystemObject?

    init(store: Store) {
        self.store = store
        reload()
        watch()
    }

    /// Applies `change` to the latest document on disk and saves it. Returns false if it failed.
    @discardableResult
    func update(_ change: (inout ToolsDocument) throws -> Void) -> Bool {
        do {
            document = try store.update(change)
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func reload() {
        do {
            let loaded = try store.load()
            if loaded != document { document = loaded }
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Watches the folder rather than the file, because writes replace the file atomically.
    private func watch() {
        let folder = store.url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.reload() } }
        source.setCancelHandler { close(fd) }
        source.resume()
        watcher = source
    }
}
