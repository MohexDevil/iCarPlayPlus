import Foundation
enum MirrorStorage {
    static let group = "group.org.icarplayplus.app"
    static var directory: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("LiveMirror", isDirectory: true)
    }
    static func activeToken() -> String? {
        guard let directory,
              let data = try? Data(contentsOf: directory.appendingPathComponent("active")),
              let token = String(data: data, encoding: .utf8),
              UUID(uuidString: token) != nil else { return nil }
        return token
    }
}
