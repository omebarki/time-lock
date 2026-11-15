import Foundation

/// Requête synchrone vers le Gardien (TCP 127.0.0.1, JSON terminé par \n).
public func tlSendRequest(_ req: TLRequest, timeoutSeconds: Int = 3) -> TLResponse? {
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }
    defer { close(fd) }

    var tv = timeval(tv_sec: timeoutSeconds, tv_usec: 0)
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

    var addr = sockaddr_in()
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = TLPaths.port.bigEndian
    addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

    let connected = withUnsafePointer(to: &addr) { ptr in
        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
            connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
    guard connected == 0 else { return nil }

    guard var payload = try? JSONEncoder().encode(req) else { return nil }
    payload.append(0x0A)
    let sent = payload.withUnsafeBytes { raw -> Int in
        write(fd, raw.baseAddress, payload.count)
    }
    guard sent == payload.count else { return nil }

    var received = Data()
    var buf = [UInt8](repeating: 0, count: 16384)
    while received.count < 1_000_000 {
        let n = read(fd, &buf, buf.count)
        if n <= 0 { break }
        received.append(contentsOf: buf[0..<n])
        if received.contains(0x0A) { break }
    }
    guard let nl = received.firstIndex(of: 0x0A) else { return nil }
    return try? JSONDecoder().decode(TLResponse.self, from: received[..<nl])
}
