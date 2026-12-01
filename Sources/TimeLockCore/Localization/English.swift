import Foundation

/// L'anglais. Vocabulaire : voir « Traductions » dans GLOSSARY.md.
struct TLEnglishStrings: TLStrings {
    // MARK: Commun

    let dayNames = ["mon": "Monday", "tue": "Tuesday", "wed": "Wednesday", "thu": "Thursday",
                    "fri": "Friday", "sat": "Saturday", "sun": "Sunday"]
    let accountTagAdmin = "admin"
    let accountTagYou = "you"
    let parentCode = "Parent code"
    let cancel = "Cancel"

    func parentCodeProblem(_ problem: TLParentCodeProblem) -> String {
        switch problem {
        case .tooShort: return "at least \(tlParentCodeMinLength) characters"
        case .mismatch: return "the two entries don't match"
        }
    }

    let guardianUnreachable = "The Guardian is not responding"

    func guardianError(_ code: TLErrorCode, retryAfterSeconds: Int) -> String {
        switch code {
        case .notConfigured: return "not set up"
        case .tooManyAttempts: return "Too many attempts — try again in \(retryAfterSeconds) s"
        case .wrongCode: return "Incorrect code"
        case .invalidQuotas: return "Invalid quotas"
        case .configWriteFailed: return "Could not write the configuration"
        case .unknownAction: return "unknown action"
        case .unknownCommand: return "unknown command"
        }
    }

    let menuClose = "Close"
    let menuCut = "Cut"
    let menuCopy = "Copy"
    let menuPaste = "Paste"
    let menuSelectAll = "Select All"

    // MARK: Bouclier

    func bannerRemaining(minutes: Int) -> String {
        "⏳ TimeLock — \(minutes) min of screen time left today. Remember to save your work!"
    }

    func shieldMessage(reason: String) -> String {
        switch reason {
        case "quota": return "Today's screen time is used up."
        case "curfew": return "It's not time to use the computer."
        case "bypass": return "A bypass attempt was detected.\nThe computer stays locked until the parent code is entered."
        case "locked": return "The computer was locked by a parent."
        default: return "Computer locked."
        }
    }

    let shieldHint = "Only a parent can unlock:"

    func shieldExtend(minutes: Int) -> String {
        minutes == 60 ? "1 hour of extra time" : "\(minutes) min of extra time"
    }

    let shieldExtendCustom = "Extra time — other duration…"
    let shieldUnlockDay = "Unlock for the whole day"
    let shieldUnlockOnly = "Unlock only"
    let shieldDurationPlaceholder = "Duration h:mm, e.g. 0:45"
    let shieldUnlockButton = "Unlock"
    let shieldInvalidDuration = "Invalid duration — h:mm format, from 0:01 to 24:00"
    let shieldStillLocked = "Code accepted — but the lock is still active (curfew?)"

    // MARK: Tableau de bord — icône de la barre de menus

    let menuTooltipUnreachable = "TimeLock — the Guardian is not responding"
    let menuTooltipNotConfigured = "TimeLock — not set up yet"

    func menuTooltipUnlocked(child: String) -> String {
        "TimeLock — \(child): unlocked for the day"
    }

    func menuTooltipRemaining(child: String, hm: String) -> String {
        "TimeLock — \(child): \(hm) left today"
    }

    // MARK: Tableau de bord — état du jour

    func dashRemainingCaption(day: String) -> String { "Time left this \(day)" }

    let dashStateNoAnswer = "No response"
    let dashStateNotConfigured = "Not set up"
    let dashNotConfiguredHint = "To do in Terminal: sudo timelockctl init"
    let dashStateUnlocked = "Unlocked"
    let dashStateUnlockedDetail = "for the day"
    let dashStateLocked = "Locked"

    func dashLockReason(_ reason: String?) -> String {
        switch reason {
        case "quota": return "quota used up"
        case "curfew": return "curfew"
        case "bypass": return "suspected bypass"
        case "locked": return "immediate lock"
        default: return "unknown reason"
        }
    }

    let dashStateFree = "Free"
    let dashStateFreeSoonDetail = "quota almost used up"
    let dashUsedPrefix = "Used "

    func dashAllowed(hm: String) -> String { "of \(hm)" }

    func dashAllowed(hm: String, extensionHM: String) -> String {
        "of \(hm), including \(extensionHM) extra"
    }

    let dashGaugeLabel = "Today's active time"

    func dashGaugeValue(usedHM: String, allowedHM: String) -> String {
        "\(usedHM) used of \(allowedHM)"
    }

    // MARK: Tableau de bord — zone du parent

    let dashCodeNotice = "The parent code is required for every change."
    let dashExtensionTitle = "Extra time"
    let dashCancelExtensions = "Cancel extra time…"

    func dashCancelExtensions(hm: String) -> String { "Cancel today's \(hm)…" }

    func dashGrantExtension(hm: String) -> String { "Grant \(hm) of extra time" }

    let dashOtherDuration = "Other duration"
    let dashOtherDurationAccessibility = "Other extra-time duration, in h:mm format"
    let dashGrant = "Grant…"
    let dashQuotasTitle = "Daily quotas"

    func dashQuotaFieldAccessibility(day: String) -> String { "\(day) quota, in h:mm format" }

    func dashQuotaStepperAccessibility(day: String, stepMinutes: Int) -> String {
        "\(day) quota, in \(stepMinutes)-minute steps"
    }

    let dashRevert = "Revert"
    let dashSave = "Save…"

    // MARK: Tableau de bord — validations et résultats

    let dashOtherDurationInvalid = "Other duration: enter it in h:mm format, from 0:01 to 24:00."

    func dashExtensionGranted(hm: String) -> String { "\(hm) of extra time granted." }

    func dashExtensionGrantedStillLocked(hm: String) -> String {
        "\(hm) of extra time granted, but the lock is still active (curfew?)."
    }

    func dashCancelExtensionsTitle(hm: String) -> String { "Cancel today's extra time (\(hm))" }

    let dashExtensionsCancelled = "Today's extra time cancelled."
    let dashQuotasInvalid =
        "Quotas: enter each duration in h:mm format, from 0:00 to 24:00. Nothing was saved."
    let dashSaveQuotasTitle = "Save the daily quotas"
    let dashQuotasSaved = "Quotas saved."
    let dashLockWarning = "⚠️ This change locks the computer immediately."
    let dashAskCode = "Enter the parent code to confirm."
    let dashValidate = "Confirm"
    let dashSending = "Sending to the Guardian…"

    // MARK: Assistant d'installation

    let setupWindowTitle = "TimeLock — Setup"
    let setupTitle = "Set Up TimeLock"
    let setupIntro = "Choose the account of the child whose screen time will be limited, then the "
        + "parent code: it alone can lift a lock, grant extra time or change the quotas."

    func setupQuotaNote(weekdayHM: String, weekendHM: String) -> String {
        "Starting daily quotas: \(weekdayHM) on weekdays, \(weekendHM) on weekends. You can adjust "
            + "them later from the Dashboard (the hourglass in the menu bar)."
    }

    let setupChildLabel = "Supervised child:"
    let setupCodeLabel = "Parent code:"
    let setupConfirmLabel = "Confirm:"
    let setupChooseAccount = "Choose an account…"
    let setupAccountAccessibility = "Supervised child's account"
    let setupConfirmAccessibility = "Parent code confirmation"
    let setupErrorAccessibility = "Input error"
    let setupLater = "Later"
    let setupConfigure = "Set Up"
    let setupConfigureAnyway = "Set Up Anyway"

    func setupAdminWarning(account: String) -> String {
        "⚠️ “\(account)” is an administrator and could uninstall TimeLock. Downgrade it to a "
            + "standard account (System Settings > Users & Groups)."
    }

    func setupAdminAlertTitle(account: String) -> String { "“\(account)” is an administrator" }

    let setupAdminAlertText = "An administrator account can uninstall TimeLock, so the lock "
        + "won't hold. It's better to downgrade it to a standard account first."
    let setupChooseAccountError = "Choose the supervised child's account."

    func setupCodeError(problem: String) -> String { "Parent code: \(problem)." }
}
