import Foundation

public enum TLPaths {
    public static let supportDir = URL(fileURLWithPath: "/Library/Application Support/TimeLock")
    public static let configFile = supportDir.appendingPathComponent("config.json")
    public static let stateFile = supportDir.appendingPathComponent("state.json")
    public static let port: UInt16 = 48931
}

/// Configuration écrite par le parent (root-only), lue par le Gardien.
public struct TLConfig: Codable {
    public var childUsername: String
    /// Quota journalier en minutes, clés "mon"..."sun".
    public var quotaMinutes: [String: Int]
    /// Couvre-feu : fenêtre AUTORISÉE en minutes depuis minuit [start, end). nil = pas de couvre-feu.
    public var curfewStartMinutes: Int?
    public var curfewEndMinutes: Int?
    public var parentCodeSaltHex: String
    public var parentCodeHashHex: String
    /// Préavis quand il reste N minutes.
    public var warnAtRemainingMinutes: [Int]

    public init(childUsername: String, quotaMinutes: [String: Int],
                curfewStartMinutes: Int? = nil, curfewEndMinutes: Int? = nil,
                parentCodeSaltHex: String, parentCodeHashHex: String,
                warnAtRemainingMinutes: [Int] = [10, 5]) {
        self.childUsername = childUsername
        self.quotaMinutes = quotaMinutes
        self.curfewStartMinutes = curfewStartMinutes
        self.curfewEndMinutes = curfewEndMinutes
        self.parentCodeSaltHex = parentCodeSaltHex
        self.parentCodeHashHex = parentCodeHashHex
        self.warnAtRemainingMinutes = warnAtRemainingMinutes
    }

    public static func defaultQuotas(weekday: Int = 120, weekend: Int = 180) -> [String: Int] {
        [
            "mon": weekday, "tue": weekday, "wed": weekday, "thu": weekday, "fri": weekday,
            "sat": weekend, "sun": weekend,
        ]
    }
}

/// État persistant du Gardien.
public struct TLState: Codable {
    public var dayKey: String
    public var usedSeconds: Int
    public var extensionSeconds: Int
    public var unlockedForDay: Bool
    public var forcedLock: Bool
    public var bypassSuspected: Bool
    public var lastBootTime: Double?
    public var lastHeartbeatEpoch: Double?
    public var failedAttempts: Int
    public var lockoutUntilEpoch: Double?

    public init() {
        dayKey = tlDayKey()
        usedSeconds = 0
        extensionSeconds = 0
        unlockedForDay = false
        forcedLock = false
        bypassSuspected = false
        lastBootTime = nil
        lastHeartbeatEpoch = nil
        failedAttempts = 0
        lockoutUntilEpoch = nil
    }
}

// MARK: - Protocole socket (JSON, une ligne par message)

public struct TLRequest: Codable {
    public var cmd: String            // "status" | "verify" | "lock-now" | "reload"
    public var role: String?          // "agent" | "ctl" | "menu"
    public var code: String?
    /// "extend" | "day" | "clear" lèvent aussi les verrouillages exceptionnels ;
    /// "set-quotas" | "cancel-extend" ne lèvent rien.
    public var action: String?
    public var minutes: Int?
    /// Pour "set-quotas" : les 7 quotas journaliers en minutes, clés "mon"..."sun".
    public var quotas: [String: Int]?

    public init(cmd: String, role: String? = nil, code: String? = nil,
                action: String? = nil, minutes: Int? = nil, quotas: [String: Int]? = nil) {
        self.cmd = cmd
        self.role = role
        self.code = code
        self.action = action
        self.minutes = minutes
        self.quotas = quotas
    }
}

public struct TLStatusPayload: Codable {
    public var childUser: String
    public var blocked: Bool
    public var reason: String?        // "quota" | "curfew" | "bypass" | "locked"
    public var remainingSeconds: Int
    public var usedSeconds: Int
    public var quotaSeconds: Int
    public var extensionSeconds: Int
    public var unlockedForDay: Bool
    public var bypassSuspected: Bool
    public var warnAtRemainingMinutes: [Int]
    /// Les 7 quotas journaliers en minutes, clés "mon"..."sun" (nil si non configuré).
    public var weeklyQuotaMinutes: [String: Int]?

    public init(childUser: String, blocked: Bool, reason: String?, remainingSeconds: Int,
                usedSeconds: Int, quotaSeconds: Int, extensionSeconds: Int,
                unlockedForDay: Bool, bypassSuspected: Bool, warnAtRemainingMinutes: [Int],
                weeklyQuotaMinutes: [String: Int]? = nil) {
        self.childUser = childUser
        self.blocked = blocked
        self.reason = reason
        self.remainingSeconds = remainingSeconds
        self.usedSeconds = usedSeconds
        self.quotaSeconds = quotaSeconds
        self.extensionSeconds = extensionSeconds
        self.unlockedForDay = unlockedForDay
        self.bypassSuspected = bypassSuspected
        self.warnAtRemainingMinutes = warnAtRemainingMinutes
        self.weeklyQuotaMinutes = weeklyQuotaMinutes
    }
}

/// Pourquoi le Gardien refuse une demande. Le Gardien (root) n'a pas de langue : il envoie
/// ce code, et chaque interface l'écrit dans la sienne (`TLStrings.guardianFailure`).
public enum TLErrorCode: String, CaseIterable {
    case notConfigured = "not-configured"
    case tooManyAttempts = "too-many-attempts"
    case wrongCode = "wrong-code"
    case invalidQuotas = "invalid-quotas"
    case configWriteFailed = "config-write-failed"
    case unknownAction = "unknown-action"
    case unknownCommand = "unknown-command"
}

public struct TLResponse: Codable {
    public var ok: Bool
    /// Le refus en français, pour `timelockctl` et les interfaces d'une version antérieure,
    /// qui ne lisent pas `errorCode`.
    public var error: String?
    /// La valeur d'un `TLErrorCode`. Une chaîne sur le fil : un code inconnu d'une interface
    /// plus ancienne ne doit pas l'empêcher de lire la réponse.
    public var errorCode: String?
    /// Pour "too-many-attempts" : le temps de blocage restant.
    public var retryAfterSeconds: Int?
    public var status: TLStatusPayload?

    public init(ok: Bool, error: String? = nil, errorCode: String? = nil,
                retryAfterSeconds: Int? = nil, status: TLStatusPayload? = nil) {
        self.ok = ok
        self.error = error
        self.errorCode = errorCode
        self.retryAfterSeconds = retryAfterSeconds
        self.status = status
    }

    /// Un refus du Gardien : son code, et le même refus en français.
    public static func failure(_ code: TLErrorCode, retryAfterSeconds: Int? = nil) -> TLResponse {
        TLResponse(ok: false,
                   error: TLLanguage.french.strings.guardianError(code, retryAfterSeconds: retryAfterSeconds ?? 0),
                   errorCode: code.rawValue,
                   retryAfterSeconds: retryAfterSeconds)
    }
}

// MARK: - Helpers date

public func tlDayKey(_ date: Date = Date()) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: date)
}

public func tlWeekdayKey(_ date: Date = Date()) -> String {
    let wd = Calendar.current.component(.weekday, from: date) // 1 = dimanche
    return ["sun", "mon", "tue", "wed", "thu", "fri", "sat"][wd - 1]
}

public func tlMinutesSinceMidnight(_ date: Date = Date()) -> Int {
    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
    return (c.hour ?? 0) * 60 + (c.minute ?? 0)
}

public func tlFormatDuration(_ seconds: Int) -> String {
    let m = max(0, seconds) / 60
    return m >= 60 ? "\(m / 60) h \(String(format: "%02d", m % 60))" : "\(m) min"
}
