import Foundation

/// Un compte macOS local « humain », candidat au rôle d'enfant surveillé.
public struct TLAccount: Equatable {
    public var name: String
    public var fullName: String
    public var isAdmin: Bool

    public init(name: String, fullName: String = "", isAdmin: Bool = false) {
        self.name = name
        self.fullName = fullName
        self.isAdmin = isAdmin
    }

    /// Ce qui distingue le compte dans une liste : nom complet, « admin », « vous ».
    public func tags(currentUser: String, strings: TLStrings) -> [String] {
        var tags: [String] = []
        if !fullName.isEmpty && fullName != name { tags.append(fullName) }
        if isAdmin { tags.append(strings.accountTagAdmin) }
        if name == currentUser { tags.append(strings.accountTagYou) }
        return tags
    }

    /// Le libellé du compte dans une liste, ex. « leo  (Léo Martin) ».
    public func label(currentUser: String, strings: TLStrings) -> String {
        let tags = tags(currentUser: currentUser, strings: strings)
        return tags.isEmpty ? name : "\(name)  (\(tags.joined(separator: ", ")))"
    }
}

/// Le compte à proposer d'emblée comme enfant surveillé : le premier compte standard qui
/// n'est pas celui de la personne qui installe. nil s'il n'y en a pas — au parent de choisir.
public func tlSuggestedChildIndex(in accounts: [TLAccount], currentUser: String) -> Int? {
    accounts.firstIndex { !$0.isAdmin && $0.name != currentUser }
}

/// Comptes locaux « humains » du Mac (uid >= 501), triés par nom.
public func tlLocalUserAccounts() -> [TLAccount] {
    guard let out = tlRunCommand("/usr/bin/dscl", [".", "-list", "/Users", "UniqueID"]) else { return [] }
    var accounts: [TLAccount] = []
    for line in out.split(separator: "\n") {
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2, let uid = Int(parts.last!), uid >= 501 else { continue }
        let name = String(parts[0])
        var fullName = ""
        if let pw = getpwnam(name), let gecos = pw.pointee.pw_gecos {
            fullName = String(cString: gecos)
        }
        accounts.append(TLAccount(name: name, fullName: fullName, isAdmin: tlIsAdminAccount(name)))
    }
    return accounts.sorted { $0.name < $1.name }
}

public func tlIsAdminAccount(_ name: String) -> Bool {
    let out = tlRunCommand("/usr/bin/dsmemberutil", ["checkmembership", "-U", name, "-G", "admin"]) ?? ""
    return out.contains("is a member")
}

/// Lance une commande et rend sa sortie standard (nil si elle n'a pas pu démarrer).
func tlRunCommand(_ path: String, _ arguments: [String]) -> String? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = arguments
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = Pipe()
    guard (try? p.run()) != nil else { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return String(data: data, encoding: .utf8)
}
