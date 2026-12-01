import Foundation

/// Tous les textes des interfaces graphiques. Une langue = une implémentation complète
/// (`French.swift`, `English.swift`, `Spanish.swift`) : le compilateur refuse une langue à
/// laquelle il manque un texte. Les durées (`hm`) arrivent déjà écrites au format h:mm.
public protocol TLStrings {
    // MARK: Commun

    /// Les jours tels qu'ils s'écrivent au milieu d'une phrase, clés "mon"..."sun".
    var dayNames: [String: String] { get }
    var accountTagAdmin: String { get }
    var accountTagYou: String { get }
    var parentCode: String { get }
    var cancel: String { get }
    func parentCodeProblem(_ problem: TLParentCodeProblem) -> String
    /// Sans point final : le Bouclier et le Tableau de bord l'affichent tel quel.
    var guardianUnreachable: String { get }
    func guardianError(_ code: TLErrorCode, retryAfterSeconds: Int) -> String

    // Le menu des raccourcis clavier, jamais affiché mais lu par VoiceOver.
    var menuClose: String { get }
    var menuCut: String { get }
    var menuCopy: String { get }
    var menuPaste: String { get }
    var menuSelectAll: String { get }

    // MARK: Bouclier — lu par l'enfant surveillé

    func bannerRemaining(minutes: Int) -> String
    /// `reason` : "quota" | "curfew" | "bypass" | "locked".
    func shieldMessage(reason: String) -> String
    var shieldHint: String { get }
    func shieldExtend(minutes: Int) -> String
    var shieldExtendCustom: String { get }
    var shieldUnlockDay: String { get }
    var shieldUnlockOnly: String { get }
    var shieldDurationPlaceholder: String { get }
    var shieldUnlockButton: String { get }
    var shieldInvalidDuration: String { get }
    var shieldStillLocked: String { get }

    // MARK: Tableau de bord — icône de la barre de menus

    var menuTooltipUnreachable: String { get }
    var menuTooltipNotConfigured: String { get }
    func menuTooltipUnlocked(child: String) -> String
    func menuTooltipRemaining(child: String, hm: String) -> String

    // MARK: Tableau de bord — état du jour

    func dashRemainingCaption(day: String) -> String
    var dashStateNoAnswer: String { get }
    var dashStateNotConfigured: String { get }
    var dashNotConfiguredHint: String { get }
    var dashStateUnlocked: String { get }
    var dashStateUnlockedDetail: String { get }
    var dashStateLocked: String { get }
    /// `reason` : "quota" | "curfew" | "bypass" | "locked", ou autre chose (raison inconnue).
    func dashLockReason(_ reason: String?) -> String
    var dashStateFree: String { get }
    var dashStateFreeSoonDetail: String { get }
    /// Le libellé qui précède le temps utilisé, espace finale comprise.
    var dashUsedPrefix: String { get }
    func dashAllowed(hm: String) -> String
    func dashAllowed(hm: String, extensionHM: String) -> String
    var dashGaugeLabel: String { get }
    func dashGaugeValue(usedHM: String, allowedHM: String) -> String

    // MARK: Tableau de bord — zone du parent

    var dashCodeNotice: String { get }
    var dashExtensionTitle: String { get }
    var dashCancelExtensions: String { get }
    func dashCancelExtensions(hm: String) -> String
    func dashGrantExtension(hm: String) -> String
    var dashOtherDuration: String { get }
    var dashOtherDurationAccessibility: String { get }
    var dashGrant: String { get }
    var dashQuotasTitle: String { get }
    func dashQuotaFieldAccessibility(day: String) -> String
    func dashQuotaStepperAccessibility(day: String, stepMinutes: Int) -> String
    var dashRevert: String { get }
    var dashSave: String { get }

    // MARK: Tableau de bord — validations et résultats

    var dashOtherDurationInvalid: String { get }
    func dashExtensionGranted(hm: String) -> String
    func dashExtensionGrantedStillLocked(hm: String) -> String
    func dashCancelExtensionsTitle(hm: String) -> String
    var dashExtensionsCancelled: String { get }
    var dashQuotasInvalid: String { get }
    var dashSaveQuotasTitle: String { get }
    var dashQuotasSaved: String { get }
    var dashLockWarning: String { get }
    var dashAskCode: String { get }
    var dashValidate: String { get }
    var dashSending: String { get }

    // MARK: Assistant d'installation

    var setupWindowTitle: String { get }
    var setupTitle: String { get }
    var setupIntro: String { get }
    func setupQuotaNote(weekdayHM: String, weekendHM: String) -> String
    var setupChildLabel: String { get }
    var setupCodeLabel: String { get }
    var setupConfirmLabel: String { get }
    var setupChooseAccount: String { get }
    var setupAccountAccessibility: String { get }
    var setupConfirmAccessibility: String { get }
    var setupErrorAccessibility: String { get }
    var setupLater: String { get }
    var setupConfigure: String { get }
    var setupConfigureAnyway: String { get }
    func setupAdminWarning(account: String) -> String
    func setupAdminAlertTitle(account: String) -> String
    var setupAdminAlertText: String { get }
    var setupChooseAccountError: String { get }
    func setupCodeError(problem: String) -> String
}

public extension TLStrings {
    /// Le jour au milieu d'une phrase : « lundi », « Monday », « lunes ».
    func dayName(_ key: String) -> String {
        dayNames[key] ?? key
    }

    /// Le jour en tête de ligne, avec sa majuscule.
    func dayLabel(_ key: String) -> String {
        let name = dayName(key)
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// Ce qu'il faut afficher quand le Gardien refuse une demande ou ne répond pas.
    /// Un Gardien d'une version antérieure n'envoie pas de code : son texte passe tel quel.
    func guardianFailure(_ response: TLResponse?) -> String {
        guard let response else { return guardianUnreachable }
        if let code = response.errorCode.flatMap(TLErrorCode.init(rawValue:)) {
            return guardianError(code, retryAfterSeconds: response.retryAfterSeconds ?? 0)
        }
        return response.error ?? guardianUnreachable
    }
}
