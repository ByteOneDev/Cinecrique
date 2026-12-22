import Foundation
import AnalyseCore

/// Persistent counterpart of `MediaAccessRegistry` (see `ApprovedMediaPolicy`).
final class ApprovedMediaStore {
    private static let migratedKey = "Cinecrique.ApprovedMediaMigrated"
    private let fileURL: URL
    private let lock = NSLock()
    private var paths: [String]
    private var index: Set<String>
    private var migrationPending: Bool

    init(directory: URL) {
        fileURL = directory.appendingPathComponent(ApprovedMediaPolicy.fileName)
        let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        if values?.isRegularFile == true, values?.isSymbolicLink != true,
           (values?.fileSize ?? 0) <= ApprovedMediaPolicy.maximumFileBytes,
           let data = try? Data(contentsOf: fileURL) {
            paths = ApprovedMediaPolicy.decode(data)
            migrationPending = false
        } else {
            // First launch of a version with this list: the user's own existing
            // projects are trusted once, then only explicit actions add media.
            // The migration is recorded in the preferences too, so a list that cannot
            // be written never makes a later launch trust state.json again.
            paths = []
            migrationPending = !FileManager.default.fileExists(atPath: fileURL.path)
                && !UserDefaults.standard.bool(forKey: Self.migratedKey)
        }
        index = Set(paths)
    }

    var needsMigration: Bool {
        lock.lock()
        defer { lock.unlock() }
        return migrationPending
    }

    func contains(_ url: URL) -> Bool {
        let path = MediaAccessRegistry.normalizedURL(url).path
        lock.lock()
        defer { lock.unlock() }
        return index.contains(path)
    }

    func add(_ url: URL) {
        add([url])
    }

    func completeMigration(with urls: [URL]) {
        lock.lock()
        guard migrationPending else {
            lock.unlock()
            return
        }
        migrationPending = false
        lock.unlock()
        UserDefaults.standard.set(true, forKey: Self.migratedKey)
        add(urls, force: true)
    }

    private func add(_ urls: [URL], force: Bool = false) {
        lock.lock()
        var changed = force
        for url in urls {
            let path = MediaAccessRegistry.normalizedURL(url).path
            guard ApprovedMediaPolicy.isAcceptable(path) else { continue }
            if index.contains(path), paths.last == path { continue }
            paths = ApprovedMediaPolicy.appending(path, to: paths)
            changed = true
        }
        index = Set(paths)
        let snapshot = paths
        lock.unlock()
        guard changed, let data = try? ApprovedMediaPolicy.encode(snapshot) else { return }
        do {
            try data.write(to: fileURL, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        } catch {
            // The in-memory list still protects this session; the next approval retries the write.
        }
    }
}
