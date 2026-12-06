import Foundation
import Network

// Serves only this explicitly started broadcast, on device loopback, behind an
// unpredictable session token. Never listens on a Wi-Fi or cellular interface.
final class MirrorHTTPServer {
    private let queue = DispatchQueue(label: "icarplayplus.mirror.http")
    private var listener: NWListener?
    private var connections: [UUID: NWConnection] = [:]
    private var active: String?
    func start() -> URL? {
        guard let token = MirrorStorage.activeToken() else { return nil }
        return queue.sync {
            if active != token || listener == nil {
                stopLocked()
                do {
                    let parameters = NWParameters.tcp
                    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 18473)
                    let next = try NWListener(using: parameters, on: 18473)
                    next.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
                    active = token
                    listener = next
                    next.start(queue: queue)
                } catch { return nil }
            }
            return URL(string: "http://127.0.0.1:18473/\(token)/live.m3u8")
        }
    }
    func stop() { queue.sync { stopLocked() } }
    private func stopLocked() {
        listener?.cancel()
        listener = nil
        active = nil
        for connection in connections.values { connection.cancel() }
        connections.removeAll()
    }
    private func accept(_ connection: NWConnection) {
        let id = UUID()
        connections[id] = connection
        connection.start(queue: queue)
        read(connection, id: id, buffer: Data())
        queue.asyncAfter(deadline: .now() + 5) { [weak self] in self?.finish(id) }
    }
    private func read(_ connection: NWConnection, id: UUID, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, done, error in
            guard let self else { return }
            var all = buffer
            if let data { all.append(data) }
            if all.count > 16384 || error != nil { self.finish(id); return }
            if let header = String(data: all, encoding: .utf8), header.contains("\r\n\r\n") {
                self.respond(header, connection: connection, id: id)
            } else if done { self.finish(id) }
            else { self.read(connection, id: id, buffer: all) }
        }
    }
    private func respond(_ request: String, connection: NWConnection, id: UUID) {
        let parts = request.components(separatedBy: "\r\n").first?.split(separator: " ") ?? []
        var body = Data()
        var status = "404 Not Found"
        var type = "text/plain"
        if parts.count >= 2, parts[0] == "GET" || parts[0] == "HEAD",
           let token = active, MirrorStorage.activeToken() == token,
           let directory = MirrorStorage.directory {
            let path = parts[1].split(separator: "?", maxSplits: 1).first?.split(separator: "/") ?? []
            if path.count == 2, path[0] == Substring(token) {
                let name = String(path[1])
                let valid = name == "live.m3u8" || name == "init.mp4" || (name.hasPrefix("seg") && name.hasSuffix(".m4s") && Int(name.dropFirst(3).dropLast(4)) != nil)
                if valid, let bytes = try? Data(contentsOf: directory.appendingPathComponent(name)) {
                    body = bytes; status = "200 OK"
                    type = name.hasSuffix(".m3u8") ? "application/vnd.apple.mpegurl" : "video/mp4"
                }
            }
        }
        var response = Data("HTTP/1.1 \(status)\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".utf8)
        if parts.first != "HEAD" { response.append(body) }
        connection.send(content: response, completion: .contentProcessed { [weak self] _ in self?.finish(id) })
    }
    private func finish(_ id: UUID) { connections.removeValue(forKey: id)?.cancel() }
}
