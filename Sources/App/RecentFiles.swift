import Foundation

/// The last firmware files that passed the check, newest first.
enum RecentFiles {
    private static let key = "recentFiles"
    private static let limit = 5

    static func load() -> [URL] {
        (UserDefaults.standard.stringArray(forKey: key) ?? [])
            .filter { FileManager.default.fileExists(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    /// Puts `url` first and returns the new list.
    static func add(_ url: URL) -> [URL] {
        let files = Array(([url] + load().filter { $0.path != url.path }).prefix(limit))
        UserDefaults.standard.set(files.map(\.path), forKey: key)
        return files
    }
}
