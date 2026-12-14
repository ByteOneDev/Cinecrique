import Foundation

/// Media files the user opened in Cinécrique on this Mac.
///
/// A path found in a project (persisted state, imported `.cinecrique` or JSON
/// project, restored snapshot) is only readable by the web view when it is in
/// this list. The list is written by the native shell alone, when the user picks
/// or drops a file, downloads a video, or imports a project that embeds its
/// media — never from data supplied by the web view or by an imported project.
public enum ApprovedMediaPolicy {
    public static let fileName = "Approved Media.json"
    public static let maximumEntries = 5_000
    public static let maximumPathBytes = 16_384
    public static let maximumFileBytes = 8 * 1_024 * 1_024

    public static func decode(_ data: Data) -> [String] {
        guard
            data.count <= maximumFileBytes,
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            (root["version"] as? NSNumber)?.intValue == 1,
            let rawPaths = root["paths"] as? [Any]
        else { return [] }
        var result: [String] = []
        for case let path as String in rawPaths where isAcceptable(path) {
            result = appending(path, to: result)
        }
        return result
    }

    public static func encode(_ paths: [String]) throws -> Data {
        let kept = paths.filter(isAcceptable).suffix(maximumEntries)
        return try JSONSerialization.data(
            withJSONObject: ["version": 1, "paths": Array(kept)],
            options: [.sortedKeys]
        )
    }

    /// Adds a path once, keeping the most recent entries when the list is full.
    public static func appending(_ path: String, to paths: [String]) -> [String] {
        guard isAcceptable(path) else { return paths }
        var next = paths.filter { $0 != path }
        next.append(path)
        if next.count > maximumEntries { next.removeFirst(next.count - maximumEntries) }
        return next
    }

    public static func isAcceptable(_ path: String) -> Bool {
        !path.isEmpty
            && path.hasPrefix("/")
            && path.utf8.count <= maximumPathBytes
            && path.rangeOfCharacter(from: .controlCharacters) == nil
    }
}
