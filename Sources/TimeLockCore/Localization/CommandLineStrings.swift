import Foundation

/// Tous les textes de `timelockctl` : aide, questions, résultats, erreurs. Une langue = une
/// implémentation complète (`FrenchCommandLine.swift`, `EnglishCommandLine.swift`,
/// `SpanishCommandLine.swift`).
///
/// Ce qui se tape ne se traduit pas : commandes, options et mots-clés (`set-quota`,
/// `--weekdays`, `all`, `off`, `mon`…`sun`) sont en anglais dans toutes les langues. Seuls
/// les noms des valeurs à fournir (`<durée>`, `<duration>`) suivent la langue.
public protocol TLCommandLineStrings {
    // MARK: Aide et erreurs

    /// L'aide complète, sans saut de ligne final.
    var help: String { get }
    /// Une erreur telle qu'elle s'écrit sur la sortie d'erreur : « Erreur : … ».
    func error(_ message: String) -> String
    func unknownCommand(_ command: String) -> String
    var needsRoot: String { get }

    // MARK: Saisies

    var inputFailed: String { get }
    var promptNewCode: String { get }
    var promptConfirmCode: String { get }
    var promptParentCode: String { get }

    // MARK: Choix du compte de l'enfant surveillé

    var noAccounts: String { get }
    var chooseAccountQuestion: String { get }
    var promptAccountNumber: String { get }
    var invalidChoice: String { get }
    /// Deux lignes : le constat, puis le conseil.
    func adminWarning(account: String) -> String
    var promptContinueAnyway: String { get }
    /// La lettre qui répond oui à `promptContinueAnyway`, en minuscule.
    var yesAnswer: String { get }
    var abortedForAdminAccount: String { get }

    // MARK: Assistant d'installation

    var noGraphicalSession: String { get }
    func assistantNotFound(path: String) -> String
    var assistantLaunchFailed: String { get }
    var setupPostponed: String { get }
    func assistantStopped(status: Int32) -> String
    var assistantInvalidReply: String { get }

    // MARK: Configuration

    var configMissing: String { get }
    var configEncodingFailed: String { get }
    func configWriteFailed(detail: String) -> String

    // MARK: Gardien

    var guardianDown: String { get }
    var refused: String { get }
    var done: String { get }

    // MARK: status

    // Les trois libellés ont la même largeur, deux-points compris : les valeurs s'alignent.
    var statusChildLabel: String { get }
    var statusTodayLabel: String { get }
    var statusStateLabel: String { get }
    var statusNotConfigured: String { get }
    /// Les durées arrivent déjà écrites (« 1 h 30 », « 45 min ») ; `extensions` : nil sans rallonge.
    func statusToday(used: String, quota: String, extensions: String?) -> String
    var statusUnlocked: String { get }
    /// `reason` : "quota" | "curfew" | "bypass" | "locked", ou autre chose, affiché tel quel.
    func statusLocked(reason: String?) -> String
    func statusFree(remaining: String) -> String
    var statusBypass: String { get }

    // MARK: init

    /// `option` : l'option telle qu'elle se tape, « --weekdays ».
    func invalidDuration(option: String) -> String
    func unknownOption(_ option: String) -> String
    var assistantExcludesChild: String { get }
    var emptyAccount: String { get }
    func accountMissing(_ account: String) -> String
    /// Deux lignes : ce qui vient d'être configuré, puis comment l'ajuster.
    func initDone(child: String, weekdayMinutes: Int, weekendMinutes: Int) -> String

    // MARK: set-quota, set-curfew, set-code, extend, lock-now

    var usageSetQuota: String { get }
    func unknownDay(_ day: String) -> String
    /// `target` : le mot-clé tel qu'il se tape (« weekdays », « sat »).
    func quotaSet(target: String, duration: String) -> String
    var usageSetCurfew: String { get }
    var curfewOff: String { get }
    func curfewSet(from: String, to: String) -> String
    var codeUpdated: String { get }
    var usageExtend: String { get }
    var lockedNow: String { get }
}
