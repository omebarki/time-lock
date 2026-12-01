import Foundation

/// `timelockctl` en anglais. Vocabulaire : voir « Traductions » dans GLOSSARY.md.
struct TLEnglishCommandLine: TLCommandLineStrings {
    // MARK: Aide et erreurs

    let help = """
        timelockctl — TimeLock, screen time control

        Setup (requires sudo):
          sudo timelockctl init [--child <account>] [--weekdays <duration>] [--weekend <duration>]
                                (without --child, a menu lists the accounts on this Mac)
          sudo timelockctl init --assistant [--weekdays <duration>] [--weekend <duration>]
                                (the installer package's window: pop-up list of accounts
                                 and parent code)
          sudo timelockctl set-quota <mon…sun|weekdays|weekend|all> <duration>   e.g. set-quota weekdays 2h
          sudo timelockctl set-curfew <HH:MM> <HH:MM> | off                      e.g. set-curfew 07:30 20:30
          sudo timelockctl set-code

        Actions (parent code required):
          timelockctl extend <duration>   extra time, e.g. extend 30
          timelockctl cancel-extend       cancels today's extra time
          timelockctl unlock-today        unlocks until midnight
          timelockctl lock-now            locks immediately (no code)

        Status:
          timelockctl status

        Durations can be written 90, 1h30, 2h …   Days: mon tue wed thu fri sat sun.
        """

    func error(_ message: String) -> String { "Error: \(message)" }

    func unknownCommand(_ command: String) -> String { "unknown command: \(command)" }

    let needsRoot = "this command changes the configuration — run it with sudo"

    // MARK: Saisies

    let inputFailed = "could not read the input"
    let promptNewCode = "New parent code: "
    let promptConfirmCode = "Confirm the code: "
    let promptParentCode = "Parent code: "

    // MARK: Choix du compte de l'enfant surveillé

    let noAccounts = "no user account found"
    let chooseAccountQuestion = "Which account should be supervised?"
    let promptAccountNumber = "Number: "
    let invalidChoice = "invalid choice"

    func adminWarning(account: String) -> String {
        """
        ⚠️  “\(account)” is an ADMINISTRATOR and could uninstall TimeLock.
           Downgrade it to a standard account (System Settings > Users & Groups).
        """
    }

    let promptContinueAnyway = "   Continue anyway? (y/N): "
    let yesAnswer = "y"
    let abortedForAdminAccount = "cancelled — downgrade the account, then run the command again"

    // MARK: Assistant d'installation

    let noGraphicalSession = "no graphical session is open — use: sudo timelockctl init"

    func assistantNotFound(path: String) -> String {
        "setup assistant not found (\(path)) — use: sudo timelockctl init"
    }

    let assistantLaunchFailed = "could not start the setup assistant"
    let setupPostponed = "Setup postponed — whenever you're ready: sudo timelockctl init --assistant"

    func assistantStopped(status: Int32) -> String { "the setup assistant stopped (status \(status))" }

    let assistantInvalidReply = "invalid reply from the setup assistant"

    // MARK: Configuration

    let configMissing = "configuration not found — run first: sudo timelockctl init --child <account>"
    let configEncodingFailed = "could not encode the configuration"

    func configWriteFailed(detail: String) -> String { "could not write the configuration: \(detail)" }

    // MARK: Gardien

    let guardianDown = "the Guardian is not responding — is it installed and running?"
    let refused = "refused"
    let done = "✓ Done."

    // MARK: status

    let statusChildLabel = "Supervised child: "
    let statusTodayLabel = "Today:            "
    let statusStateLabel = "State:            "
    let statusNotConfigured = "(not set up)"

    func statusToday(used: String, quota: String, extensions: String?) -> String {
        "\(used) used / quota \(quota)" + (extensions.map { " + extra time \($0)" } ?? "")
    }

    let statusUnlocked = "🔓 unlocked for the day"

    func statusLocked(reason: String?) -> String {
        let why: String
        switch reason {
        case "quota": why = "quota used up"
        case "curfew": why = "curfew"
        case "bypass": why = "suspected bypass"
        case "locked": why = "locked by a parent"
        default: why = reason ?? "?"
        }
        return "🔒 locked (\(why))"
    }

    func statusFree(remaining: String) -> String { "✓ free — \(remaining) left" }

    let statusBypass = "⚠️  Suspected bypass (restarts the Guardian did not see)"

    // MARK: init

    func invalidDuration(option: String) -> String { "invalid duration for \(option)" }

    func unknownOption(_ option: String) -> String { "unknown option: \(option)" }

    let assistantExcludesChild =
        "--assistant and --child are mutually exclusive: the assistant lists the accounts on this Mac"
    let emptyAccount = "empty account name"

    func accountMissing(_ account: String) -> String { "the macOS account “\(account)” does not exist" }

    func initDone(child: String, weekdayMinutes: Int, weekendMinutes: Int) -> String {
        """
        ✓ TimeLock set up for “\(child)”: \(weekdayMinutes) min on weekdays, \(weekendMinutes) min on weekends.
          Adjust with set-quota / set-curfew. Status: timelockctl status
        """
    }

    // MARK: set-quota, set-curfew, set-code, extend, lock-now

    let usageSetQuota = "usage: set-quota <mon…sun|weekdays|weekend|all> <duration>"

    func unknownDay(_ day: String) -> String { "unknown day: \(day) (mon tue wed thu fri sat sun)" }

    func quotaSet(target: String, duration: String) -> String { "✓ Quota for \(target): \(duration)" }

    let usageSetCurfew = "usage: set-curfew <HH:MM allowed from> <HH:MM allowed until> | off"
    let curfewOff = "✓ Curfew turned off"

    func curfewSet(from: String, to: String) -> String {
        "✓ Computer allowed from \(from) to \(to), locked outside those hours"
    }

    let codeUpdated = "✓ Parent code updated"
    let usageExtend = "usage: extend <duration>, e.g. extend 30 or extend 1h"
    let lockedNow = "✓ Locked immediately (to unlock: parent code on the Shield, or unlock-today)"
}
