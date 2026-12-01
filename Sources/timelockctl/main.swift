import Foundation
import TimeLockCore

// timelockctl — outil du parent. Les commandes de configuration exigent sudo
// (le fichier de config appartient à root) ; les commandes d'action passent par
// le Gardien et demandent le code parent.

let dayKeys = tlDayKeys
// Ce qui se tape (commandes, options, mots-clés) est en anglais et ne change pas ; ce qui
// se lit suit la langue du compte qui tape la commande.
let language = TLLanguage.forCommandLine()
/// Les textes propres à la ligne de commande.
let cli = language.commandLineStrings
/// Les textes partagés avec les interfaces graphiques (code parent, refus du Gardien).
let ui = language.strings

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((cli.error(message) + "\n").utf8))
    exit(1)
}

func requireRoot() {
    guard geteuid() == 0 else { fail(cli.needsRoot) }
}

func promptSecret(_ prompt: String) -> String {
    guard let raw = getpass(prompt) else { fail(cli.inputFailed) }
    return String(cString: raw)
}

func promptNewCode() -> (saltHex: String, hashHex: String) {
    let first = promptSecret(cli.promptNewCode)
    guard first.count >= tlParentCodeMinLength else { fail(ui.parentCodeProblem(.tooShort)) }
    let second = promptSecret(cli.promptConfirmCode)
    if let problem = tlParentCodeProblem(first, confirmation: second) { fail(ui.parentCodeProblem(problem)) }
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
    guard !accounts.isEmpty else { fail(cli.noAccounts) }
    print(cli.chooseAccountQuestion)
    let currentUser = ProcessInfo.processInfo.environment["SUDO_USER"] ?? NSUserName()
    for (i, account) in accounts.enumerated() {
        print("  \(i + 1). \(account.label(currentUser: currentUser, strings: ui))")
    }
    print(cli.promptAccountNumber, terminator: "")
    guard let line = readLine(), let index = Int(line.trimmingCharacters(in: .whitespaces)),
          (1...accounts.count).contains(index) else {
        fail(cli.invalidChoice)
    }
    let chosen = accounts[index - 1]
    if chosen.isAdmin {
        print(cli.adminWarning(account: chosen.name))
        print(cli.promptContinueAnyway, terminator: "")
        guard readLine()?.trimmingCharacters(in: .whitespaces).lowercased() == cli.yesAnswer else {
            fail(cli.abortedForAdminAccount)
        }
    }
    return chosen.name
}

/// Ouvre l'Assistant d'installation dans la session graphique ouverte et rend ce que le
/// parent y a choisi. L'assistant tourne sous le compte de cette session, sans privilège :
/// seul son résultat, revalidé ici, remonte jusqu'à root.
func runSetupAssistant(weekday: Int, weekend: Int) -> TLSetupResult {
    let console = try? FileManager.default.attributesOfItem(atPath: "/dev/console")
    guard let uid = (console?[.ownerAccountID] as? NSNumber)?.uint32Value, uid != 0 else {
        fail(cli.noGraphicalSession)
    }
    // À côté de timelockctl (paquet, dossier de compilation), sinon à son emplacement installé.
    let sibling = Bundle.main.executableURL?.resolvingSymlinksInPath()
        .deletingLastPathComponent().appendingPathComponent("timelock-setup").path
    let installed = "/usr/local/libexec/timelock/timelock-setup"
    let assistant = sibling.flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil } ?? installed
    guard FileManager.default.isExecutableFile(atPath: assistant) else {
        fail(cli.assistantNotFound(path: assistant))
    }

    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    p.arguments = ["asuser", "\(uid)", "/usr/bin/sudo", "-H", "-u", "#\(uid)",
                   assistant, "\(weekday)", "\(weekend)"]
    let pipe = Pipe()
    p.standardOutput = pipe
    guard (try? p.run()) != nil else { fail(cli.assistantLaunchFailed) }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()

    guard p.terminationStatus == 0 else {
        if p.terminationStatus == 1 { // « Plus tard » : un choix du parent, pas une erreur
            print(cli.setupPostponed)
            exit(1)
        }
        fail(cli.assistantStopped(status: p.terminationStatus))
    }
    guard let result = try? JSONDecoder().decode(TLSetupResult.self, from: data), result.isWellFormed else {
        fail(cli.assistantInvalidReply)
    }
    return result
}

func loadConfigOrFail() -> TLConfig {
    guard let data = try? Data(contentsOf: TLPaths.configFile),
          let cfg = try? JSONDecoder().decode(TLConfig.self, from: data) else {
        fail(cli.configMissing)
    }
    return cfg
}

func saveConfig(_ cfg: TLConfig) {
    try? FileManager.default.createDirectory(at: TLPaths.supportDir, withIntermediateDirectories: true)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    guard let data = try? encoder.encode(cfg) else { fail(cli.configEncodingFailed) }
    do {
        try data.write(to: TLPaths.configFile, options: .atomic)
    } catch {
        fail(cli.configWriteFailed(detail: error.localizedDescription))
    }
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: TLPaths.configFile.path)
    _ = tlSendRequest(TLRequest(cmd: "reload", role: "ctl"))
}

func sendVerified(action: String, minutes: Int? = nil) {
    let code = promptSecret(cli.promptParentCode)
    guard let response = tlSendRequest(TLRequest(cmd: "verify", role: "ctl", code: code,
                                                 action: action, minutes: minutes)) else {
        fail(cli.guardianDown)
    }
    guard response.ok else { fail(refusal(response)) }
    print(cli.done)
}

/// Le refus du Gardien dans la langue de la commande ; celui d'un Gardien d'une version
/// antérieure, qui n'envoie pas de code, passe tel quel.
func refusal(_ response: TLResponse) -> String {
    if let code = response.errorCode.flatMap(TLErrorCode.init(rawValue:)) {
        return ui.guardianError(code, retryAfterSeconds: response.retryAfterSeconds ?? 0)
    }
    return response.error ?? cli.refused
}

func printStatus() {
    guard let response = tlSendRequest(TLRequest(cmd: "status", role: "ctl")),
          let s = response.status else {
        fail(cli.guardianDown)
    }
    print(cli.statusChildLabel + (s.childUser.isEmpty ? cli.statusNotConfigured : s.childUser))
    print(cli.statusTodayLabel + cli.statusToday(
        used: tlFormatDuration(s.usedSeconds), quota: tlFormatDuration(s.quotaSeconds),
        extensions: s.extensionSeconds > 0 ? tlFormatDuration(s.extensionSeconds) : nil))
    if s.unlockedForDay {
        print(cli.statusStateLabel + cli.statusUnlocked)
    } else if s.blocked {
        print(cli.statusStateLabel + cli.statusLocked(reason: s.reason))
    } else {
        print(cli.statusStateLabel + cli.statusFree(remaining: tlFormatDuration(s.remainingSeconds)))
    }
    if s.bypassSuspected {
        print(cli.statusBypass)
    }
}

func printHelp() {
    print(cli.help)
}

/// Les arguments de la commande, sans le `-AppleLanguages '(es)'` qui force une langue :
/// celui-là est lu par Foundation (voir `TLLanguage.forCommandLine`).
func commandArguments() -> [String] {
    var args = Array(CommandLine.arguments.dropFirst())
    while let index = args.firstIndex(of: "-AppleLanguages") {
        args.removeSubrange(index..<min(index + 2, args.count))
    }
    return args
}

let args = commandArguments()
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
        case "--weekdays":
            i += 1
            guard i < args.count, let v = parseDurationMinutes(args[i]) else {
                fail(cli.invalidDuration(option: "--weekdays"))
            }
            weekday = v
        case "--weekend":
            i += 1
            guard i < args.count, let v = parseDurationMinutes(args[i]) else {
                fail(cli.invalidDuration(option: "--weekend"))
            }
            weekend = v
        default:
            fail(cli.unknownOption(args[i]))
        }
        i += 1
    }
    let childUser: String
    let code: (saltHex: String, hashHex: String)
    if useAssistant {
        guard child == nil else { fail(cli.assistantExcludesChild) }
        let chosen = runSetupAssistant(weekday: weekday, weekend: weekend)
        guard getpwnam(chosen.childUsername) != nil else { fail(cli.accountMissing(chosen.childUsername)) }
        childUser = chosen.childUsername
        code = (chosen.parentCodeSaltHex, chosen.parentCodeHashHex)
    } else {
        childUser = child ?? selectChildAccount()
        guard !childUser.isEmpty else { fail(cli.emptyAccount) }
        guard getpwnam(childUser) != nil else { fail(cli.accountMissing(childUser)) }
        code = promptNewCode()
    }
    let cfg = TLConfig(childUsername: childUser,
                       quotaMinutes: TLConfig.defaultQuotas(weekday: weekday, weekend: weekend),
                       parentCodeSaltHex: code.saltHex,
                       parentCodeHashHex: code.hashHex)
    saveConfig(cfg)
    print(cli.initDone(child: childUser, weekdayMinutes: weekday, weekendMinutes: weekend))

case "set-quota":
    requireRoot()
    guard args.count == 3, let minutes = parseDurationMinutes(args[2]) else {
        fail(cli.usageSetQuota)
    }
    var cfg = loadConfigOrFail()
    let target = args[1].lowercased()
    let keys: [String]
    switch target {
    case "weekdays": keys = ["mon", "tue", "wed", "thu", "fri"]
    case "weekend": keys = ["sat", "sun"]
    case "all": keys = dayKeys
    default:
        guard dayKeys.contains(target) else { fail(cli.unknownDay(target)) }
        keys = [target]
    }
    for k in keys { cfg.quotaMinutes[k] = minutes }
    saveConfig(cfg)
    print(cli.quotaSet(target: target, duration: tlFormatDuration(minutes * 60)))

case "set-curfew":
    requireRoot()
    var cfg = loadConfigOrFail()
    if args.count == 2, args[1] == "off" {
        cfg.curfewStartMinutes = nil
        cfg.curfewEndMinutes = nil
        saveConfig(cfg)
        print(cli.curfewOff)
    } else {
        guard args.count == 3, let start = parseClock(args[1]), let end = parseClock(args[2]), start < end else {
            fail(cli.usageSetCurfew)
        }
        cfg.curfewStartMinutes = start
        cfg.curfewEndMinutes = end
        saveConfig(cfg)
        print(cli.curfewSet(from: args[1], to: args[2]))
    }

case "set-code":
    requireRoot()
    var cfg = loadConfigOrFail()
    let code = promptNewCode()
    cfg.parentCodeSaltHex = code.saltHex
    cfg.parentCodeHashHex = code.hashHex
    saveConfig(cfg)
    print(cli.codeUpdated)

case "extend":
    guard args.count == 2, let minutes = parseDurationMinutes(args[1]), minutes > 0 else {
        fail(cli.usageExtend)
    }
    sendVerified(action: "extend", minutes: minutes)

case "cancel-extend":
    sendVerified(action: "cancel-extend")

case "unlock-today":
    sendVerified(action: "day")

case "lock-now":
    guard let response = tlSendRequest(TLRequest(cmd: "lock-now", role: "ctl")), response.ok else {
        fail(cli.guardianDown)
    }
    print(cli.lockedNow)

case "status":
    printStatus()

case "help", "--help", "-h":
    printHelp()

default:
    printHelp()
    fail(cli.unknownCommand(command))
}
