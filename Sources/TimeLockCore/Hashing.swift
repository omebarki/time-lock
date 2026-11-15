import Foundation
import CryptoKit

public func tlRandomSaltHex() -> String {
    var bytes = [UInt8](repeating: 0, count: 16)
    _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
    return bytes.map { String(format: "%02x", $0) }.joined()
}

public func tlHashCode(_ code: String, saltHex: String) -> String {
    var data = Data()
    var i = saltHex.startIndex
    while i < saltHex.endIndex, let j = saltHex.index(i, offsetBy: 2, limitedBy: saltHex.endIndex) {
        if let b = UInt8(saltHex[i..<j], radix: 16) { data.append(b) }
        i = j
    }
    data.append(contentsOf: Array(code.utf8))
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}
