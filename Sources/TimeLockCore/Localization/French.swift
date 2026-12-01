import Foundation

/// Le français : la langue d'origine de TimeLock, et celle de `timelockctl`.
struct TLFrenchStrings: TLStrings {
    // MARK: Commun

    let dayNames = ["mon": "lundi", "tue": "mardi", "wed": "mercredi", "thu": "jeudi",
                    "fri": "vendredi", "sat": "samedi", "sun": "dimanche"]
    let accountTagAdmin = "admin"
    let accountTagYou = "vous"
    let parentCode = "Code parent"
    let cancel = "Annuler"

    func parentCodeProblem(_ problem: TLParentCodeProblem) -> String {
        switch problem {
        case .tooShort: return "\(tlParentCodeMinLength) caractères minimum"
        case .mismatch: return "les deux saisies ne correspondent pas"
        }
    }

    let guardianUnreachable = "Le Gardien ne répond pas"

    func guardianError(_ code: TLErrorCode, retryAfterSeconds: Int) -> String {
        switch code {
        case .notConfigured: return "non configuré"
        case .tooManyAttempts: return "Trop d'essais — réessayez dans \(retryAfterSeconds) s"
        case .wrongCode: return "Code incorrect"
        case .invalidQuotas: return "Quotas invalides"
        case .configWriteFailed: return "Écriture de la configuration impossible"
        case .unknownAction: return "action inconnue"
        case .unknownCommand: return "commande inconnue"
        }
    }

    let menuClose = "Fermer"
    let menuCut = "Couper"
    let menuCopy = "Copier"
    let menuPaste = "Coller"
    let menuSelectAll = "Tout sélectionner"

    // MARK: Bouclier

    func bannerRemaining(minutes: Int) -> String {
        "⏳ TimeLock — il reste \(minutes) min d'écran aujourd'hui. Pense à sauvegarder !"
    }

    func shieldMessage(reason: String) -> String {
        switch reason {
        case "quota": return "Le temps d'écran d'aujourd'hui est épuisé."
        case "curfew": return "Ce n'est pas l'heure d'utiliser l'ordinateur."
        case "bypass": return "Un contournement a été détecté.\nL'ordinateur reste verrouillé jusqu'au code parent."
        case "locked": return "L'ordinateur a été verrouillé par un parent."
        default: return "Ordinateur verrouillé."
        }
    }

    let shieldHint = "Seul un parent peut déverrouiller :"

    func shieldExtend(minutes: Int) -> String {
        minutes == 60 ? "Rallonge d'1 heure" : "Rallonge de \(minutes) min"
    }

    let shieldExtendCustom = "Rallonge — autre durée…"
    let shieldUnlockDay = "Débloquer toute la journée"
    let shieldUnlockOnly = "Déverrouiller seulement"
    let shieldDurationPlaceholder = "Durée h:mm, ex. 0:45"
    let shieldUnlockButton = "Déverrouiller"
    let shieldInvalidDuration = "Durée invalide — format h:mm, de 0:01 à 24:00"
    let shieldStillLocked = "Code accepté — mais le verrouillage reste actif (couvre-feu ?)"

    // MARK: Tableau de bord — icône de la barre de menus

    let menuTooltipUnreachable = "TimeLock — le Gardien ne répond pas"
    let menuTooltipNotConfigured = "TimeLock — pas encore configuré"

    func menuTooltipUnlocked(child: String) -> String {
        "TimeLock — \(child) : débloqué pour la journée"
    }

    func menuTooltipRemaining(child: String, hm: String) -> String {
        "TimeLock — \(child) : il reste \(hm) aujourd'hui"
    }

    // MARK: Tableau de bord — état du jour

    func dashRemainingCaption(day: String) -> String { "Temps restant ce \(day)" }

    let dashStateNoAnswer = "Sans réponse"
    let dashStateNotConfigured = "Non configuré"
    let dashNotConfiguredHint = "À faire dans le Terminal : sudo timelockctl init"
    let dashStateUnlocked = "Débloqué"
    let dashStateUnlockedDetail = "pour la journée"
    let dashStateLocked = "Verrouillé"

    func dashLockReason(_ reason: String?) -> String {
        switch reason {
        case "quota": return "quota épuisé"
        case "curfew": return "couvre-feu"
        case "bypass": return "contournement suspecté"
        case "locked": return "verrouillage immédiat"
        default: return "raison inconnue"
        }
    }

    let dashStateFree = "Libre"
    let dashStateFreeSoonDetail = "quota bientôt épuisé"
    let dashUsedPrefix = "Utilisé "

    func dashAllowed(hm: String) -> String { "sur \(hm)" }

    func dashAllowed(hm: String, extensionHM: String) -> String {
        "sur \(hm), dont \(extensionHM) de rallonge"
    }

    let dashGaugeLabel = "Temps actif du jour"

    func dashGaugeValue(usedHM: String, allowedHM: String) -> String {
        "\(usedHM) utilisé sur \(allowedHM)"
    }

    // MARK: Tableau de bord — zone du parent

    let dashCodeNotice = "Le code parent est demandé à chaque validation."
    let dashExtensionTitle = "Rallonge"
    let dashCancelExtensions = "Annuler les rallonges…"

    func dashCancelExtensions(hm: String) -> String { "Annuler les \(hm) du jour…" }

    func dashGrantExtension(hm: String) -> String { "Accorder une rallonge de \(hm)" }

    let dashOtherDuration = "Autre durée"
    let dashOtherDurationAccessibility = "Autre durée de rallonge, au format h:mm"
    let dashGrant = "Accorder…"
    let dashQuotasTitle = "Quotas journaliers"

    func dashQuotaFieldAccessibility(day: String) -> String { "Quota du \(day), au format h:mm" }

    func dashQuotaStepperAccessibility(day: String, stepMinutes: Int) -> String {
        "Quota du \(day), par pas de \(stepMinutes) minutes"
    }

    let dashRevert = "Rétablir"
    let dashSave = "Enregistrer…"

    // MARK: Tableau de bord — validations et résultats

    let dashOtherDurationInvalid = "Autre durée : écrivez-la au format h:mm, de 0:01 à 24:00."

    func dashExtensionGranted(hm: String) -> String { "Rallonge de \(hm) accordée." }

    func dashExtensionGrantedStillLocked(hm: String) -> String {
        "Rallonge de \(hm) accordée, mais le verrouillage reste actif (couvre-feu ?)."
    }

    func dashCancelExtensionsTitle(hm: String) -> String { "Annuler les rallonges du jour (\(hm))" }

    let dashExtensionsCancelled = "Rallonges du jour annulées."
    let dashQuotasInvalid =
        "Quotas : écrivez chaque durée au format h:mm, de 0:00 à 24:00. Rien n'a été enregistré."
    let dashSaveQuotasTitle = "Enregistrer les quotas journaliers"
    let dashQuotasSaved = "Quotas enregistrés."
    let dashLockWarning = "⚠️ Ce réglage verrouille l'ordinateur immédiatement."
    let dashAskCode = "Saisissez le code parent pour valider."
    let dashValidate = "Valider"
    let dashSending = "Envoi au Gardien…"

    // MARK: Assistant d'installation

    let setupWindowTitle = "TimeLock — installation"
    let setupTitle = "Configurer TimeLock"
    let setupIntro = "Choisissez le compte de l'enfant dont le temps d'écran sera limité, puis le code "
        + "parent : lui seul lèvera un verrouillage, accordera une rallonge ou modifiera les quotas."

    func setupQuotaNote(weekdayHM: String, weekendHM: String) -> String {
        "Quotas journaliers de départ : \(weekdayHM) en semaine, \(weekendHM) le week-end. Ils se "
            + "règlent ensuite depuis le Tableau de bord (le sablier de la barre de menus)."
    }

    let setupChildLabel = "Enfant surveillé :"
    let setupCodeLabel = "Code parent :"
    let setupConfirmLabel = "Confirmation :"
    let setupChooseAccount = "Choisir un compte…"
    let setupAccountAccessibility = "Compte de l'enfant surveillé"
    let setupConfirmAccessibility = "Confirmation du code parent"
    let setupErrorAccessibility = "Erreur de saisie"
    let setupLater = "Plus tard"
    let setupConfigure = "Configurer"
    let setupConfigureAnyway = "Configurer quand même"

    func setupAdminWarning(account: String) -> String {
        "⚠️ « \(account) » est administrateur : il pourra désinstaller TimeLock. Rétrogradez-le "
            + "en compte standard (Réglages Système > Utilisateurs et groupes)."
    }

    func setupAdminAlertTitle(account: String) -> String { "« \(account) » est administrateur" }

    let setupAdminAlertText = "Un compte administrateur peut désinstaller TimeLock : le "
        + "verrouillage ne tiendra pas. Mieux vaut d'abord le rétrograder en compte standard."
    let setupChooseAccountError = "Choisissez le compte de l'enfant surveillé."

    func setupCodeError(problem: String) -> String { "Code parent : \(problem)." }
}
