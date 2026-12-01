import Foundation
import TimeLockCore

// timelockctl — outil du parent. Les commandes de configuration exigent sudo
// (le fichier de config appartient à root) ; les commandes d'action passent par
// le Gardien et demandent le code parent.

let dayKeys = tlDayKeys
/// La ligne de commande reste en français, quelle que soit la langue de la session.
let french = TLLanguage.french.strings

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
    guard first.count >= tlParentCodeMinLength else { fail(french.parentCodeProblem(.tooShort)) }
    let second = promptSecret("Confirmez le code : ")
    if let problem = tlParentCodeProblem(first, confirmation: second) { fail(french.parentCodeProblem(problem)) }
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

/// Menu interactif : choisir le compte de l'enfant parmi les comptes du Mac.
func selectChildAccount() -> String {
    let accounts = tlLocalUserAccounts()
    guard !accounts.isEmpty else { fail("aucun compte utilisateur trouvé") }
    print("Quel compte faut-il surveiller ?")
    let currentUser = ProcessInfo.processInfo.environment["SUDO_USER"] ?? NSUserName()
    for (i, account) in accounts.enumerated() {
        print("  \(i + 1). \(account.label(currentUser: currentUser, strings: french))")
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

/// Ouvre l'Assistant d'installation dans la session graphique ouverte et rend ce que le
/// parent y a choisi. L'assistant tourne sous le compte de cette session, sans privilège :
/// seul son résultat, revalidé ici, remonte jusqu'à root.
func runSetupAssistant(weekday: Int, weekend: Int) -> TLSetupResult {
    let console = try? FileManager.default.attributesOfItem(atPath: "/dev/console")
    guard let uid = (console?[.ownerAccountID] as? NSNumber)?.uint32Value, uid != 0 else {
        fail("aucune session graphique ouverte — utilisez : sudo timelockctl init")
    }
    // À côté de timelockctl (paquet, dossier de compilation), sinon à son emplacement installé.
    let sibling = Bundle.main.executableURL?.resolvingSymlinksInPath()
        .deletingLastPathComponent().appendingPathComponent("timelock-setup").path
    let installed = "/usr/local/libexec/timelock/timelock-setup"
    let assistant = sibling.flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil } ?? installed
    guard FileManager.default.isExecutableFile(atPath: assistant) else {
        fail("assistant introuvable (\(assistant)) — utilisez : sudo timelockctl init")
    }

    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    p.arguments = ["asuser", "\(uid)", "/usr/bin/sudo", "-H", "-u", "#\(uid)",
                   assistant, "\(weekday)", "\(weekend)"]
    let pipe = Pipe()
    p.standardOutput = pipe
    guard (try? p.run()) != nil else { fail("lancement de l'assistant impossible") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()

    guard p.terminationStatus == 0 else {
        if p.terminationStatus == 1 { // « Plus tard » : un choix du parent, pas une erreur
            print("Configuration reportée — quand vous voudrez : sudo timelockctl init --assistant")
            exit(1)
        }
        fail("l'assistant s'est arrêté (code \(p.terminationStatus))")
    }
    guard let result = try? JSONDecoder().decode(TLSetupResult.self, from: data), result.isWellFormed else {
        fail("réponse de l'assistant invalide")
    }
    return result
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
      sudo timelockctl init --assistant [--semaine <durée>] [--weekend <durée>]
                            (la fenêtre du paquet d'installation : liste déroulante des
                             comptes et code parent)
      sudo timelockctl set-quota <jour|semaine|weekend|tous> <durée>   ex : set-quota semaine 2h
      sudo timelockctl set-curfew <HH:MM> <HH:MM> | off                ex : set-curfew 07:30 20:30
      sudo timelockctl set-code

    Actions (code parent demandé) :
      timelockctl extend <durée>      rallonge, ex : extend 30
      timelockctl cancel-extend       annule les rallonges du jour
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
    var useAssistant = false
    var weekday = 120
    var weekend = 180
    var i = 1
    while i < args.count {
        switch args[i] {
        case "--child":
            i += 1; child = i < args.count ? args[i] : nil
        case "--assistant":
            useAssistant = true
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
    let childUser: String
    let code: (saltHex: String, hashHex: String)
    if useAssistant {
        guard child == nil else { fail("--assistant et --child s'excluent : l'assistant propose les comptes du Mac") }
        let chosen = runSetupAssistant(weekday: weekday, weekend: weekend)
        guard getpwnam(chosen.childUsername) != nil else {
            fail("le compte macOS « \(chosen.childUsername) » n'existe pas")
        }
        childUser = chosen.childUsername
        code = (chosen.parentCodeSaltHex, chosen.parentCodeHashHex)
    } else {
        childUser = child ?? selectChildAccount()
        guard !childUser.isEmpty else { fail("compte vide") }
        guard getpwnam(childUser) != nil else { fail("le compte macOS « \(childUser) » n'existe pas") }
        code = promptNewCode()
    }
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

case "cancel-extend":
    sendVerified(action: "cancel-extend")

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
