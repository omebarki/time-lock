import Foundation
import TimeLockCore

/// Le Gardien : compte le temps actif, décide du verrouillage, vérifie le code parent.
/// Tout l'état est manipulé sur la main queue.
final class Daemon {
    private let tickInterval = 5
    private let idleThresholdSeconds = 240.0
    /// Délai de grâce avant déconnexion forcée quand le Bouclier ne donne plus signe de vie.
    private let agentGraceSeconds = 75.0

    private var config: TLConfig?
    private var state = TLState()
    private var server: TLServer?
    private var lastAgentContact = Date.distantPast
    private var lastSave = Date.distantPast
    private var lastBootoutAttempt = Date.distantPast

    // MARK: - Démarrage

    func start() {
        try? FileManager.default.createDirectory(at: TLPaths.supportDir,
                                                 withIntermediateDirectories: true)
        loadConfig()
        loadState()
        checkForUnseenBoots()
        saveState(force: true)

        server = TLServer { [weak self] req in
            self?.handle(req) ?? TLResponse(ok: false, error: "shutdown")
        }
        if server?.start() != true {
            NSLog("TimeLock: impossible d'écouter sur le port \(TLPaths.port) — arrêt")
            exit(1) // launchd (KeepAlive) relancera
        }

        Timer.scheduledTimer(withTimeInterval: Double(tickInterval), repeats: true) { [weak self] _ in
            self?.tick()
        }
        NSLog("TimeLock: Gardien démarré (enfant surveillé : \(config?.childUsername ?? "non configuré"))")
    }

    private func loadConfig() {
        guard let data = try? Data(contentsOf: TLPaths.configFile),
              let cfg = try? JSONDecoder().decode(TLConfig.self, from: data) else {
            config = nil
            return
        }
        config = cfg
    }

    private func loadState() {
        guard let data = try? Data(contentsOf: TLPaths.stateFile),
              let st = try? JSONDecoder().decode(TLState.self, from: data) else {
            state = TLState()
            return
        }
        state = st
    }

    private func saveState(force: Bool = false) {
        let now = Date()
        guard force || now.timeIntervalSince(lastSave) > 30 else { return }
        lastSave = now
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: TLPaths.stateFile, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600],
                                               ofItemAtPath: TLPaths.stateFile.path)
    }

    /// Détection de contournement : des redémarrages que le Gardien n'a jamais vus
    /// (typiquement le mode sans échec, où les daemons tiers ne tournent pas).
    private func checkForUnseenBoots() {
        guard let boot = currentBootTimeEpoch() else { return }
        defer { state.lastBootTime = boot }
        guard let lastKnownBoot = state.lastBootTime, abs(boot - lastKnownBoot) > 1 else {
            return // même boot qu'avant (simple redémarrage du daemon) ou premier lancement
        }
        let reference = state.lastHeartbeatEpoch ?? lastKnownBoot
        let boots = rebootsSince(reference)
        if boots > 1 {
            state.bypassSuspected = true
            NSLog("TimeLock: \(boots) redémarrages depuis le dernier battement — contournement suspecté, verrouillage jusqu'au code parent")
        }
    }

    // MARK: - Boucle principale

    private func tick() {
        let now = Date()
        rolloverIfNeeded(now)
        state.lastHeartbeatEpoch = now.timeIntervalSince1970

        guard let cfg = config else {
            saveState()
            return
        }

        let onConsole = consoleUsername() == cfg.childUsername
        let verdict = currentVerdict(now)

        if onConsole && verdict == nil {
            let idle = hidIdleSeconds() ?? 0
            if idle < idleThresholdSeconds {
                state.usedSeconds += tickInterval
            }
        }

        if onConsole, verdict != nil {
            // Fail-closed : si le Bouclier ne répond plus, on ferme la session.
            if now.timeIntervalSince(lastAgentContact) > agentGraceSeconds,
               now.timeIntervalSince(lastBootoutAttempt) > 30 {
                lastBootoutAttempt = now
                bootoutSession(username: cfg.childUsername)
            }
        }

        saveState()
    }

    private func rolloverIfNeeded(_ now: Date) {
        let key = tlDayKey(now)
        guard key != state.dayKey else { return }
        state.dayKey = key
        state.usedSeconds = 0
        state.extensionSeconds = 0
        state.unlockedForDay = false
        state.forcedLock = false
        saveState(force: true)
    }

    // MARK: - Règles

    private func quotaSeconds(_ now: Date = Date()) -> Int {
        guard let cfg = config else { return 0 }
        return (cfg.quotaMinutes[tlWeekdayKey(now)] ?? 120) * 60
    }

    private func curfewBlocked(_ now: Date) -> Bool {
        guard let cfg = config,
              let start = cfg.curfewStartMinutes,
              let end = cfg.curfewEndMinutes else { return false }
        let m = tlMinutesSinceMidnight(now)
        return m < start || m >= end
    }

    /// nil = libre ; sinon la raison du verrouillage.
    private func currentVerdict(_ now: Date) -> String? {
        if state.bypassSuspected { return "bypass" }
        if state.forcedLock { return "locked" }
        if state.unlockedForDay { return nil }
        if curfewBlocked(now) { return "curfew" }
        if state.usedSeconds >= quotaSeconds(now) + state.extensionSeconds { return "quota" }
        return nil
    }

    // MARK: - Requêtes

    private func handle(_ req: TLRequest) -> TLResponse {
        switch req.cmd {
        case "status":
            if req.role == "agent" { lastAgentContact = Date() }
            return TLResponse(ok: true, status: statusPayload())
        case "verify":
            return verify(req)
        case "lock-now":
            state.forcedLock = true
            state.unlockedForDay = false
            saveState(force: true)
            return TLResponse(ok: true, status: statusPayload())
        case "reload":
            loadConfig()
            return TLResponse(ok: true, status: statusPayload())
        default:
            return TLResponse(ok: false, error: "commande inconnue")
        }
    }

    private func statusPayload() -> TLStatusPayload {
        let now = Date()
        let quota = quotaSeconds(now)
        let remaining = quota + state.extensionSeconds - state.usedSeconds
        return TLStatusPayload(
            childUser: config?.childUsername ?? "",
            blocked: currentVerdict(now) != nil,
            reason: currentVerdict(now),
            remainingSeconds: state.unlockedForDay ? Int.max / 2 : max(0, remaining),
            usedSeconds: state.usedSeconds,
            quotaSeconds: quota,
            extensionSeconds: state.extensionSeconds,
            unlockedForDay: state.unlockedForDay,
            bypassSuspected: state.bypassSuspected,
            warnAtRemainingMinutes: config?.warnAtRemainingMinutes ?? [10, 5],
            weeklyQuotaMinutes: config?.quotaMinutes
        )
    }

    private func verify(_ req: TLRequest) -> TLResponse {
        guard let cfg = config else { return TLResponse(ok: false, error: "non configuré") }
        let now = Date().timeIntervalSince1970

        if let until = state.lockoutUntilEpoch, now < until {
            let wait = Int(until - now)
            return TLResponse(ok: false, error: "Trop d'essais — réessayez dans \(wait) s")
        }
        guard let code = req.code,
              tlHashCode(code, saltHex: cfg.parentCodeSaltHex) == cfg.parentCodeHashHex else {
            state.failedAttempts += 1
            if state.failedAttempts >= 5 {
                state.failedAttempts = 0
                state.lockoutUntilEpoch = now + 300
            }
            saveState(force: true)
            return TLResponse(ok: false, error: "Code incorrect")
        }

        state.failedAttempts = 0
        state.lockoutUntilEpoch = nil

        switch req.action ?? "clear" {
        case "extend":
            liftExceptionalLocks()
            let minutes = min(max(req.minutes ?? 15, tlExtensionMinutesRange.lowerBound),
                              tlExtensionMinutesRange.upperBound)
            state.extensionSeconds += minutes * 60
        case "day":
            liftExceptionalLocks()
            state.unlockedForDay = true
        case "clear":
            liftExceptionalLocks()
        case "cancel-extend":
            // Réglage pur : ne lève aucun verrouillage.
            state.extensionSeconds = 0
        case "set-quotas":
            // Réglage pur : ne lève aucun verrouillage. Le Gardien revalide tout ce qu'il reçoit.
            guard let quotas = req.quotas, tlQuotasAreValid(quotas) else {
                saveState(force: true)
                return TLResponse(ok: false, error: "Quotas invalides")
            }
            guard writeQuotas(quotas) else {
                saveState(force: true)
                return TLResponse(ok: false, error: "Écriture de la configuration impossible")
            }
        default:
            saveState(force: true)
            return TLResponse(ok: false, error: "action inconnue")
        }
        saveState(force: true)
        return TLResponse(ok: true, status: statusPayload())
    }

    /// Un code parent valide accompagnant une levée (rallonge, déblocage du jour,
    /// déverrouillage simple) efface le verrouillage immédiat et le contournement suspecté.
    private func liftExceptionalLocks() {
        state.bypassSuspected = false
        state.forcedLock = false
    }

    /// Écrit les nouveaux quotas dans la configuration (ADR 0002). Repart du fichier
    /// sur disque pour ne pas écraser un réglage fait entre-temps par `timelockctl`.
    private func writeQuotas(_ quotas: [String: Int]) -> Bool {
        let onDisk = (try? Data(contentsOf: TLPaths.configFile))
            .flatMap { try? JSONDecoder().decode(TLConfig.self, from: $0) }
        guard var cfg = onDisk ?? config else { return false }
        cfg.quotaMinutes = quotas
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(cfg),
              (try? data.write(to: TLPaths.configFile, options: .atomic)) != nil else { return false }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600],
                                               ofItemAtPath: TLPaths.configFile.path)
        config = cfg
        return true
    }
}
