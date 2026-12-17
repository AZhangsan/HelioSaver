import Foundation

/// Shared by the per-saver location helper and every display in the screen saver host.
struct LocationSchedule: Codable {
    enum State: String, Codable {
        case pending, ready, cached, unavailable, denied
    }

    let state: State
    let checked: Date
    var updated: Date?
    var events: [[Int]]?

    static func file(for saver: Bundle) -> URL? {
        guard let domain = saver.bundleIdentifier, !domain.isEmpty else { return nil }
        let directory = saver.bundleURL.deletingLastPathComponent()
        var library = directory.deletingLastPathComponent()
        // The screen saver host may have a container-specific home directory.
        if directory.lastPathComponent != "Screen Savers" || library.lastPathComponent != "Library"
            || library.path == "/Library" {
            guard let userLibrary = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
            else { return nil }
            library = userLibrary
        }
        return library.appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent(domain, isDirectory: true).appendingPathComponent("Sunlight.plist")
    }

    static func read(_ file: URL?) -> Self? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? PropertyListDecoder().decode(Self.self, from: data)
    }

    func write(to file: URL) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                    attributes: [.posixPermissions: 0o700])
        let data = try PropertyListEncoder().encode(self)
        try data.write(to: file, options: .atomic)
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    func validEvents(count: Int) -> [[Int]]? {
        guard state != .denied, state != .pending, updated != nil,
              let events, (1...512).contains(events.count) else { return nil }
        var previous = Int.min
        for pair in events {
            guard pair.count == 2, pair[0] > previous, (0..<count).contains(pair[1]) else { return nil }
            previous = pair[0]
        }
        return events
    }

    func isCurrent(at date: Date) -> Bool {
        guard let updated else { return false }
        return (-120...86_400).contains(date.timeIntervalSince(updated))
    }
}
