import Foundation

enum ChannelLibrary {
    static let changed = Notification.Name("iCarPlayPlus.channelLibraryChanged")
    private static func location() throws -> URL {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return folder.appendingPathComponent("channels.json")
    }
    static func load() -> [Channel] {
        guard let url = try? location(), let data = try? Data(contentsOf: url),
              let channels = try? JSONDecoder().decode([Channel].self, from: data) else { return [] }
        return channels
    }
    static func save(_ channels: [Channel]) throws {
        let url = try location()
        try JSONEncoder().encode(channels).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var excluded = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? excluded.setResourceValues(values)
        NotificationCenter.default.post(name: changed, object: nil)
    }
}
