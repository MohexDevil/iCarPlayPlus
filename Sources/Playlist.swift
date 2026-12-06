import Foundation
struct Channel: Identifiable, Hashable, Codable {
    var id: String { url.absoluteString }
    let title: String
    let url: URL
}
enum Playlist {
    static func parse(_ text: String, base: URL? = nil) -> [Channel] {
        var name: String?
        var result: [Channel] = []
        var seen = Set<URL>()
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("#EXTINF:") {
                var quoted = false
                var separator: String.Index?
                for index in line.indices {
                    if line[index] == "\"" { quoted.toggle() }
                    if line[index] == "," && !quoted { separator = index; break }
                }
                name = separator.map { String(line[line.index(after: $0)...]).trimmingCharacters(in: .whitespaces) }
            } else if !line.isEmpty && !line.hasPrefix("#") {
                defer { name = nil }
                guard let url = URL(string: line, relativeTo: base)?.absoluteURL,
                      let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
                      url.host != nil, seen.insert(url).inserted else { continue }
                result.append(Channel(title: name.flatMap { $0.isEmpty ? nil : $0 } ?? url.lastPathComponent, url: url))
            }
        }
        return result
    }
}
