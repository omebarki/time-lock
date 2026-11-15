import Foundation
import TimeLockCore

// timelockctl — outil du parent. Les commandes de configuration exigent sudo
// (le fichier de config appartient à root) ; les commandes d'action passent par
// le Gardien et demandent le code parent.

let dayKeys = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
let dayNamesFR = ["mon": "lundi", "tue": "mardi", "wed": "mercredi", "thu": "jeudi",
                  "fri": "vendredi", "sat": "samedi", "sun": "dimanche"]

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("Erreur : \(message)\n".utf8))
    exit(1)
}

func requireRoot() {
    guard geteuid() == 0 else { fail("cette commande modifie la configuration — lancez-la avec sudo") }
}

func promptSecret(_ prompt: String) -> String {
    guard let raw = getpass(prompt) else { fail("saisie impossible") }
    return String(cString: raw)
}

func promptNewCode() -> (saltHex: String, hashHex: String) {
    let first = promptSecret("Nouveau code parent : ")
    guard first.count >= 4 else { fail("4 caractères minimum") }
    let second = promptSecret("Confirmez le code : ")
    guard first == second else { fail("les deux saisies ne correspondent pas") }
    let salt = tlRandomSaltHex()
    return (salt, tlHashCode(first, saltHex: salt))
}

func parseDurationMinutes(_ text: String) -> Int? {
    let lower = text.lowercased().replacingOccurrences(of: " ", with: "")
    if let plain = Int(lower) { return plain }
    guard let hIndex = lower.firstIndex(of: "h") else { return nil }
    let hours = Int(lower[..<hIndex]) ?? 0
    let minutesPart = String(lower[lower.index(after: hIndex)...])
    let minutes = minutesPart.isEmpty ? 0 : (Int(minutesPart) ?? -1)
    guard hours >= 0, minutes >= 0 else { return nil }
    return hours * 60 + minutes
}

func parseClock(_ text: String) -> Int? {
    let parts = text.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
    return parts[0] * 60 + parts[1]
}

func runCommand(_ path: String, _ arguments: [String]) -> String? {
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

func isAdminAccount(_ name: String) -> Bool {
    let out = runCommand("/usr/bin/dsmemberutil", ["checkmembership", "-U", name, "-G", "admin"]) ?? ""
    return out.contains("is a member")
}

/// Comptes locaux « humains » du Mac (uid >= 501).
func localUserAccounts() -> [(name: String, fullName: String, isAdmin: Bool)] {
    guard let out = runCommand("/usr/bin/dscl", [".", "-list", "/Users", "UniqueID"]) else { return [] }
    var accounts: [(String, String, Bool)] = []
    for line in out.split(separator: "\n") {
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2, let uid = Int(parts.last!), uid >= 501 else { continue }
        let name = String(parts[0])
        var fullName = ""
        if let pw = getpwnam(name), let gecos = pw.pointee.pw_gecos {
            fullName = String(cString: gecos)
        }
        accounts.append((name, fullName, isAdminAccount(name)))
    }
    return accounts.sorted { $0.0 < $1.0 }
}

/// Menu interactif : choisir le compte de l'enfant parmi les comptes du Mac.
func selectChildAccount() -> String {
    let accounts = localUserAccounts()
    guard !accounts.isEmpty else { fail("aucun compte utilisateur trouvé") }
    print("Quel compte faut-il surveiller ?")
    let currentUser = ProcessInfo.processInfo.environment["SUDO_USER"] ?? NSUserName()
    for (i, account) in accounts.enumerated() {
        var tags: [String] = []
        if !account.fullName.isEmpty && account.fullName != account.name { tags.append(account.fullName) }
        if account.isAdmin { tags.append("admin") }
        if account.name == currentUser { tags.append("vous") }
        let suffix = tags.isEmpty ? "" : "  (\(tags.joined(separator: ", ")))"
        print("  \(i + 1). \(account.name)\(suffix)")
    }
    print("Numéro : ", terminator: "")
    guard let line = readLine(), let index = Int(line.trimmingCharacters(in: .whitespaces)),
          (1...accounts.count).contains(index) else {
        fail("choix invalide")
    }
    let chosen = accounts[index - 1]
    if chosen.isAdmin {
        print("⚠️  « \(chosen.name) » est ADMINISTRATEUR : il pourra désinstaller TimeLock.")
        print("   Rétrogradez-le en compte standard (Réglages Système > Utilisateurs et groupes).")
        print("   Continuer quand même ? (o/N) : ", terminator: "")
        guard readLine()?.lowercased() == "o" else { fail("abandonné — rétrogradez le compte puis relancez") }
    }
    return chosen.name
}

func loadConfigOrFail() -> TLConfig {
    guard let data = try? Data(contentsOf: TLPaths.configFile),
          let cfg = try? JSONDecoder().decode(TLConfig.self, from: data) else {
        fail("configuration introuvable — lancez d'abord : sudo timelockctl init --child <compte>")
    }
    return cfg
}

func saveConfig(_ cfg: TLConfig) {
    try? FileManager.default.createDirectory(at: TLPaths.supportDir, withIntermediateDirectories: true)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    guard let data = try? encoder.encode(cfg) else { fail("encodage impossible") }
    do {
        try data.write(to: TLPaths.configFile, options: .atomic)
    } catch {
        fail("écriture impossible : \(error.localizedDescription)")
    }
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: TLPaths.configFile.path)
    _ = tlSendRequest(TLRequest(cmd: "reload", role: "ctl"))
}

func sendVerified(action: String, minutes: Int? = nil) {
    let code = promptSecret("Code parent : ")
    guard let response = tlSendRequest(TLRequest(cmd: "verify", role: "ctl", code: code,
                                                 action: action, minutes: minutes)) else {
        fail("le Gardien ne répond pas — est-il installé et démarré ?")
    }
    guard response.ok else { fail(response.error ?? "refusé") }
    print("✓ Fait.")
}

func printStatus() {
    guard let response = tlSendRequest(TLRequest(cmd: "status", role: "ctl")),
          let s = response.status else {
        fail("le Gardien ne répond pas — est-il installé et démarré ?")
    }
    print("Enfant surveillé : \(s.childUser.isEmpty ? "(non configuré)" : s.childUser)")
    print("Aujourd'hui      : \(tlFormatDuration(s.usedSeconds)) utilisées / quota \(tlFormatDuration(s.quotaSeconds))"
          + (s.extensionSeconds > 0 ? " + rallonges \(tlFormatDuration(s.extensionSeconds))" : ""))
    if s.unlockedForDay {
        print("État             : 🔓 débloqué pour la journée")
    } else if s.blocked {
        let reasons = ["quota": "quota épuisé", "curfew": "couvre-feu",
                       "bypass": "contournement suspecté", "locked": "verrouillé par le parent"]
        print("État             : 🔒 verrouillé (\(reasons[s.reason ?? ""] ?? s.reason ?? "?"))")
    } else {
        print("État             : ✓ libre — il reste \(tlFormatDuration(s.remainingSeconds))")
    }
    if s.bypassSuspected {
        print("⚠️  Contournement suspecté (redémarrages non vus par le Gardien)")
    }
}

func printHelp() {
    print("""
    timelockctl — TimeLock, contrôle du temps d'écran

    Configuration (sudo requis) :
      sudo timelockctl init [--child <compte>] [--semaine <durée>] [--weekend <durée>]
                            (sans --child, un menu propose les comptes du Mac)
      sudo timelockctl set-quota <jour|semaine|weekend|tous> <durée>   ex : set-quota semaine 2h
      sudo timelockctl set-curfew <HH:MM> <HH:MM> | off                ex : set-curfew 07:30 20:30
      sudo timelockctl set-code

    Actions (code parent demandé) :
      timelockctl extend <durée>      rallonge, ex : extend 30
      timelockctl unlock-today        débloque jusqu'à minuit
      timelockctl lock-now            verrouille immédiatement (sans code)

    Consultation :
      timelockctl status

    Les durées acceptent : 90, 1h30, 2h …   Les jours : mon tue wed thu fri sat sun.
    """)
}

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else {
    printHelp()
    exit(0)
}

switch command {
case "init":
    requireRoot()
    var child: String?
    var weekday = 120
    var weekend = 180
    var i = 1
    while i < args.count {
        switch args[i] {
        case "--child":
            i += 1; child = i < args.count ? args[i] : nil
        case "--semaine":
            i += 1
            guard i < args.count, let v = parseDurationMinutes(args[i]) else { fail("durée --semaine invalide") }
            weekday = v
        case "--weekend":
            i += 1
            guard i < args.count, let v = parseDurationMinutes(args[i]) else { fail("durée --weekend invalide") }
            weekend = v
        default:
            fail("option inconnue : \(args[i])")
        }
        i += 1
    }
    let childUser = child ?? selectChildAccount()
    guard !childUser.isEmpty else { fail("compte vide") }
    guard getpwnam(childUser) != nil else { fail("le compte macOS « \(childUser) » n'existe pas") }
    let code = promptNewCode()
    let cfg = TLConfig(childUsername: childUser,
                       quotaMinutes: TLConfig.defaultQuotas(weekday: weekday, weekend: weekend),
                       parentCodeSaltHex: code.saltHex,
                       parentCodeHashHex: code.hashHex)
    saveConfig(cfg)
    print("✓ TimeLock configuré pour « \(childUser) » : \(weekday) min en semaine, \(weekend) min le week-end.")
    print("  Ajustez avec set-quota / set-curfew. État : timelockctl status")

case "set-quota":
    requireRoot()
    guard args.count == 3, let minutes = parseDurationMinutes(args[2]) else {
        fail("usage : set-quota <jour|semaine|weekend|tous> <durée>")
    }
    var cfg = loadConfigOrFail()
    let target = args[1].lowercased()
    let keys: [String]
    switch target {
    case "semaine": keys = ["mon", "tue", "wed", "thu", "fri"]
    case "weekend": keys = ["sat", "sun"]
    case "tous": keys = dayKeys
    default:
        guard dayKeys.contains(target) else { fail("jour inconnu : \(target) (mon tue wed thu fri sat sun)") }
        keys = [target]
    }
    for k in keys { cfg.quotaMinutes[k] = minutes }
    saveConfig(cfg)
    print("✓ Quota \(target) : \(tlFormatDuration(minutes * 60))")

case "set-curfew":
    requireRoot()
    var cfg = loadConfigOrFail()
    if args.count == 2, args[1] == "off" {
        cfg.curfewStartMinutes = nil
        cfg.curfewEndMinutes = nil
        saveConfig(cfg)
        print("✓ Couvre-feu désactivé")
    } else {
        guard args.count == 3, let start = parseClock(args[1]), let end = parseClock(args[2]), start < end else {
            fail("usage : set-curfew <HH:MM début autorisé> <HH:MM fin autorisée> | off")
        }
        cfg.curfewStartMinutes = start
        cfg.curfewEndMinutes = end
        saveConfig(cfg)
        print("✓ Ordinateur autorisé de \(args[1]) à \(args[2]), verrouillé en dehors")
    }

case "set-code":
    requireRoot()
    var cfg = loadConfigOrFail()
    let code = promptNewCode()
    cfg.parentCodeSaltHex = code.saltHex
    cfg.parentCodeHashHex = code.hashHex
    saveConfig(cfg)
    print("✓ Code parent mis à jour")

case "extend":
    guard args.count == 2, let minutes = parseDurationMinutes(args[1]), minutes > 0 else {
        fail("usage : extend <durée>, ex : extend 30 ou extend 1h")
    }
    sendVerified(action: "extend", minutes: minutes)

case "unlock-today":
    sendVerified(action: "day")

case "lock-now":
    guard let response = tlSendRequest(TLRequest(cmd: "lock-now", role: "ctl")), response.ok else {
        fail("le Gardien ne répond pas")
    }
    print("✓ Verrouillé immédiatement (déverrouillage : code parent sur l'écran-bouclier, ou unlock-today)")

case "status":
    printStatus()

case "help", "--help", "-h":
    printHelp()

default:
    printHelp()
    fail("commande inconnue : \(command)")
}
