import Foundation
import TimeLockCore

/// Serveur TCP local minimaliste : une requête JSON par connexion, réponse JSON, fermeture.
/// Les requêtes sont traitées sur la main queue (état du Gardien non partagé ailleurs).
final class TLServer {
    private let handler: (TLRequest) -> TLResponse
    private var serverFD: Int32 = -1

    init(handler: @escaping (TLRequest) -> TLResponse) {
        self.handler = handler
    }

    func start() -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = TLPaths.port.bigEndian
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let bound = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                bind(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0, listen(fd, 16) == 0 else {
            close(fd)
            return false
        }
        serverFD = fd

        Thread.detachNewThread { [weak self] in
            self?.acceptLoop()
        }
        return true
    }

    private func acceptLoop() {
        while serverFD >= 0 {
            let conn = accept(serverFD, nil, nil)
            guard conn >= 0 else { continue }
            handleConnection(conn)
        }
    }

    private func handleConnection(_ conn: Int32) {
        defer { close(conn) }
        var tv = timeval(tv_sec: 3, tv_usec: 0)
        setsockopt(conn, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(conn, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var received = Data()
        var buf = [UInt8](repeating: 0, count: 16384)
        while received.count < 65536 {
            let n = read(conn, &buf, buf.count)
            if n <= 0 { break }
            received.append(contentsOf: buf[0..<n])
            if received.contains(0x0A) { break }
        }
        guard let nl = received.firstIndex(of: 0x0A),
              let req = try? JSONDecoder().decode(TLRequest.self, from: received[..<nl]) else { return }

        var response = TLResponse(ok: false, error: "internal")
        DispatchQueue.main.sync {
            response = self.handler(req)
        }
        guard var out = try? JSONEncoder().encode(response) else { return }
        out.append(0x0A)
        _ = out.withUnsafeBytes { raw -> Int in
            write(conn, raw.baseAddress, out.count)
        }
    }
}
