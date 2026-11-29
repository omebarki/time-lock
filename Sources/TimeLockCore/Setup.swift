import Foundation

/// Longueur minimale du code parent.
public let tlParentCodeMinLength = 4

/// Ce que l'Assistant d'installation rend à `timelockctl init --assistant` (JSON, une ligne
/// sur la sortie standard) : l'enfant surveillé choisi et le code parent, déjà haché —
/// le code en clair ne quitte jamais l'assistant.
public struct TLSetupResult: Codable, Equatable {
    public var childUsername: String
    public var parentCodeSaltHex: String
    public var parentCodeHashHex: String

    public init(childUsername: String, parentCodeSaltHex: String, parentCodeHashHex: String) {
        self.childUsername = childUsername
        self.parentCodeSaltHex = parentCodeSaltHex
        self.parentCodeHashHex = parentCodeHashHex
    }

    /// Hache `code` avec un sel neuf.
    public init(childUsername: String, code: String) {
        let salt = tlRandomSaltHex()
        self.init(childUsername: childUsername, parentCodeSaltHex: salt,
                  parentCodeHashHex: tlHashCode(code, saltHex: salt))
    }

    /// L'assistant tourne sans privilège : `timelockctl`, en root, revalide ce qu'il reçoit
    /// (un sel de 16 octets et un SHA-256, en hexadécimal) avant d'écrire la configuration.
    public var isWellFormed: Bool {
        let isHex: (String, Int) -> Bool = { text, count in
            text.count == count && text.allSatisfy { $0.isASCII && $0.isHexDigit }
        }
        return !childUsername.isEmpty && isHex(parentCodeSaltHex, 32) && isHex(parentCodeHashHex, 64)
    }
}

/// Pourquoi une saisie de code parent est refusée (nil = acceptée).
public func tlParentCodeProblem(_ code: String, confirmation: String) -> String? {
    if code.count < tlParentCodeMinLength { return "\(tlParentCodeMinLength) caractères minimum" }
    if code != confirmation { return "les deux saisies ne correspondent pas" }
    return nil
}
