import Foundation
enum BrowserMediaLibrary {
    private static func file() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("browserMedia.json")
    }
    static func load() -> [Channel] {
        guard let url = try? file(), let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Channel].self, from: data)) ?? []
    }
    static func add(_ channel: Channel) throws {
        var items = load().filter { $0.url != channel.url }
        items.insert(channel, at: 0)
        try JSONEncoder().encode(Array(items.prefix(20))).write(to: file(), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        NotificationCenter.default.post(name: ChannelLibrary.changed, object: nil)
    }
}
