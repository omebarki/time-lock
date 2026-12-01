import Foundation

/// `timelockctl` en français.
struct TLFrenchCommandLine: TLCommandLineStrings {
    // MARK: Aide et erreurs

    let help = """
        timelockctl — TimeLock, contrôle du temps d'écran

        Configuration (sudo requis) :
          sudo timelockctl init [--child <compte>] [--weekdays <durée>] [--weekend <durée>]
                                (sans --child, un menu propose les comptes du Mac)
          sudo timelockctl init --assistant [--weekdays <durée>] [--weekend <durée>]
                                (la fenêtre du paquet d'installation : liste déroulante des
                                 comptes et code parent)
          sudo timelockctl set-quota <mon…sun|weekdays|weekend|all> <durée>   ex : set-quota weekdays 2h
          sudo timelockctl set-curfew <HH:MM> <HH:MM> | off                   ex : set-curfew 07:30 20:30
          sudo timelockctl set-code

        Actions (code parent demandé) :
          timelockctl extend <durée>      rallonge, ex : extend 30
          timelockctl cancel-extend       annule les rallonges du jour
          timelockctl unlock-today        débloque jusqu'à minuit
          timelockctl lock-now            verrouille immédiatement (sans code)

        Consultation :
          timelockctl status

        Les durées acceptent : 90, 1h30, 2h …   Les jours : mon tue wed thu fri sat sun.
        """

    func error(_ message: String) -> String { "Erreur : \(message)" }

    func unknownCommand(_ command: String) -> String { "commande inconnue : \(command)" }

    let needsRoot = "cette commande modifie la configuration — lancez-la avec sudo"

    // MARK: Saisies

    let inputFailed = "saisie impossible"
    let promptNewCode = "Nouveau code parent : "
    let promptConfirmCode = "Confirmez le code : "
    let promptParentCode = "Code parent : "

    // MARK: Choix du compte de l'enfant surveillé

    let noAccounts = "aucun compte utilisateur trouvé"
    let chooseAccountQuestion = "Quel compte faut-il surveiller ?"
    let promptAccountNumber = "Numéro : "
    let invalidChoice = "choix invalide"

    func adminWarning(account: String) -> String {
        """
        ⚠️  « \(account) » est ADMINISTRATEUR : il pourra désinstaller TimeLock.
           Rétrogradez-le en compte standard (Réglages Système > Utilisateurs et groupes).
        """
    }

    let promptContinueAnyway = "   Continuer quand même ? (o/N) : "
    let yesAnswer = "o"
    let abortedForAdminAccount = "abandonné — rétrogradez le compte puis relancez"

    // MARK: Assistant d'installation

    let noGraphicalSession = "aucune session graphique ouverte — utilisez : sudo timelockctl init"

    func assistantNotFound(path: String) -> String {
        "assistant introuvable (\(path)) — utilisez : sudo timelockctl init"
    }

    let assistantLaunchFailed = "lancement de l'assistant impossible"
    let setupPostponed = "Configuration reportée — quand vous voudrez : sudo timelockctl init --assistant"

    func assistantStopped(status: Int32) -> String { "l'assistant s'est arrêté (code \(status))" }

    let assistantInvalidReply = "réponse de l'assistant invalide"

    // MARK: Configuration

    let configMissing = "configuration introuvable — lancez d'abord : sudo timelockctl init --child <compte>"
    let configEncodingFailed = "encodage impossible"

    func configWriteFailed(detail: String) -> String { "écriture impossible : \(detail)" }

    // MARK: Gardien

    let guardianDown = "le Gardien ne répond pas — est-il installé et démarré ?"
    let refused = "refusé"
    let done = "✓ Fait."

    // MARK: status

    let statusChildLabel = "Enfant surveillé : "
    let statusTodayLabel = "Aujourd'hui      : "
    let statusStateLabel = "État             : "
    let statusNotConfigured = "(non configuré)"

    func statusToday(used: String, quota: String, extensions: String?) -> String {
        "\(used) utilisées / quota \(quota)" + (extensions.map { " + rallonges \($0)" } ?? "")
    }

    let statusUnlocked = "🔓 débloqué pour la journée"

    func statusLocked(reason: String?) -> String {
        let why: String
        switch reason {
        case "quota": why = "quota épuisé"
        case "curfew": why = "couvre-feu"
        case "bypass": why = "contournement suspecté"
        case "locked": why = "verrouillé par le parent"
        default: why = reason ?? "?"
        }
        return "🔒 verrouillé (\(why))"
    }

    func statusFree(remaining: String) -> String { "✓ libre — il reste \(remaining)" }

    let statusBypass = "⚠️  Contournement suspecté (redémarrages non vus par le Gardien)"

    // MARK: init

    func invalidDuration(option: String) -> String { "durée \(option) invalide" }

    func unknownOption(_ option: String) -> String { "option inconnue : \(option)" }

    let assistantExcludesChild = "--assistant et --child s'excluent : l'assistant propose les comptes du Mac"
    let emptyAccount = "compte vide"

    func accountMissing(_ account: String) -> String { "le compte macOS « \(account) » n'existe pas" }

    func initDone(child: String, weekdayMinutes: Int, weekendMinutes: Int) -> String {
        """
        ✓ TimeLock configuré pour « \(child) » : \(weekdayMinutes) min en semaine, \(weekendMinutes) min le week-end.
          Ajustez avec set-quota / set-curfew. État : timelockctl status
        """
    }

    // MARK: set-quota, set-curfew, set-code, extend, lock-now

    let usageSetQuota = "usage : set-quota <mon…sun|weekdays|weekend|all> <durée>"

    func unknownDay(_ day: String) -> String { "jour inconnu : \(day) (mon tue wed thu fri sat sun)" }

    func quotaSet(target: String, duration: String) -> String { "✓ Quota \(target) : \(duration)" }

    let usageSetCurfew = "usage : set-curfew <HH:MM début autorisé> <HH:MM fin autorisée> | off"
    let curfewOff = "✓ Couvre-feu désactivé"

    func curfewSet(from: String, to: String) -> String {
        "✓ Ordinateur autorisé de \(from) à \(to), verrouillé en dehors"
    }

    let codeUpdated = "✓ Code parent mis à jour"
    let usageExtend = "usage : extend <durée>, ex : extend 30 ou extend 1h"
    let lockedNow = "✓ Verrouillé immédiatement (déverrouillage : code parent sur l'écran-bouclier, ou unlock-today)"
}
