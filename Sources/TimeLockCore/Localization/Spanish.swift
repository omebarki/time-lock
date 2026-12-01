import Foundation

/// L'espagnol. Vocabulaire : voir « Traductions » dans GLOSSARY.md. Tutoiement, comme macOS ;
/// « el Mac » plutôt que « ordenador » ou « computadora », pour valoir des deux côtés de l'Atlantique.
struct TLSpanishStrings: TLStrings {
    // MARK: Commun

    let dayNames = ["mon": "lunes", "tue": "martes", "wed": "miércoles", "thu": "jueves",
                    "fri": "viernes", "sat": "sábado", "sun": "domingo"]
    let accountTagAdmin = "admin"
    let accountTagYou = "tú"
    let parentCode = "Código parental"
    let cancel = "Cancelar"

    func parentCodeProblem(_ problem: TLParentCodeProblem) -> String {
        switch problem {
        case .tooShort: return "mínimo \(tlParentCodeMinLength) caracteres"
        case .mismatch: return "las dos entradas no coinciden"
        }
    }

    let guardianUnreachable = "El Guardián no responde"

    func guardianError(_ code: TLErrorCode, retryAfterSeconds: Int) -> String {
        switch code {
        case .notConfigured: return "sin configurar"
        case .tooManyAttempts: return "Demasiados intentos — inténtalo de nuevo en \(retryAfterSeconds) s"
        case .wrongCode: return "Código incorrecto"
        case .invalidQuotas: return "Cuotas no válidas"
        case .configWriteFailed: return "No se ha podido escribir la configuración"
        case .unknownAction: return "acción desconocida"
        case .unknownCommand: return "comando desconocido"
        }
    }

    let menuClose = "Cerrar"
    let menuCut = "Cortar"
    let menuCopy = "Copiar"
    let menuPaste = "Pegar"
    let menuSelectAll = "Seleccionar todo"

    // MARK: Bouclier

    func bannerRemaining(minutes: Int) -> String {
        "⏳ TimeLock — quedan \(minutes) min de pantalla hoy. ¡Acuérdate de guardar!"
    }

    func shieldMessage(reason: String) -> String {
        switch reason {
        case "quota": return "El tiempo de pantalla de hoy se ha agotado."
        case "curfew": return "No es hora de usar el Mac."
        case "bypass": return "Se ha detectado un intento de evasión.\nEl Mac sigue bloqueado hasta introducir el código parental."
        case "locked": return "Un padre o tutor ha bloqueado el Mac."
        default: return "Mac bloqueado."
        }
    }

    let shieldHint = "Solo un padre o tutor puede desbloquear:"

    func shieldExtend(minutes: Int) -> String {
        minutes == 60 ? "Tiempo extra de 1 hora" : "Tiempo extra de \(minutes) min"
    }

    let shieldExtendCustom = "Tiempo extra — otra duración…"
    let shieldUnlockDay = "Desbloquear todo el día"
    let shieldUnlockOnly = "Solo desbloquear"
    let shieldDurationPlaceholder = "Duración h:mm, p. ej. 0:45"
    let shieldUnlockButton = "Desbloquear"
    let shieldInvalidDuration = "Duración no válida — formato h:mm, de 0:01 a 24:00"
    let shieldStillLocked = "Código aceptado — pero el bloqueo sigue activo (¿toque de queda?)"

    // MARK: Tableau de bord — icône de la barre de menus

    let menuTooltipUnreachable = "TimeLock — el Guardián no responde"
    let menuTooltipNotConfigured = "TimeLock — aún sin configurar"

    func menuTooltipUnlocked(child: String) -> String {
        "TimeLock — \(child): desbloqueado por hoy"
    }

    func menuTooltipRemaining(child: String, hm: String) -> String {
        "TimeLock — \(child): quedan \(hm) hoy"
    }

    // MARK: Tableau de bord — état du jour

    func dashRemainingCaption(day: String) -> String { "Tiempo restante este \(day)" }

    let dashStateNoAnswer = "Sin respuesta"
    let dashStateNotConfigured = "Sin configurar"
    let dashNotConfiguredHint = "Pendiente en Terminal: sudo timelockctl init"
    let dashStateUnlocked = "Desbloqueado"
    let dashStateUnlockedDetail = "por hoy"
    let dashStateLocked = "Bloqueado"

    func dashLockReason(_ reason: String?) -> String {
        switch reason {
        case "quota": return "cuota agotada"
        case "curfew": return "toque de queda"
        case "bypass": return "sospecha de evasión"
        case "locked": return "bloqueo inmediato"
        default: return "motivo desconocido"
        }
    }

    let dashStateFree = "Libre"
    let dashStateFreeSoonDetail = "cuota casi agotada"
    let dashUsedPrefix = "Usado "

    func dashAllowed(hm: String) -> String { "de \(hm)" }

    func dashAllowed(hm: String, extensionHM: String) -> String {
        "de \(hm), con \(extensionHM) de tiempo extra"
    }

    let dashGaugeLabel = "Tiempo activo de hoy"

    func dashGaugeValue(usedHM: String, allowedHM: String) -> String {
        "\(usedHM) usado de \(allowedHM)"
    }

    // MARK: Tableau de bord — zone du parent

    let dashCodeNotice = "El código parental se pide en cada cambio."
    let dashExtensionTitle = "Tiempo extra"
    let dashCancelExtensions = "Anular el tiempo extra…"

    func dashCancelExtensions(hm: String) -> String { "Anular \(hm) de hoy…" }

    func dashGrantExtension(hm: String) -> String { "Conceder \(hm) de tiempo extra" }

    let dashOtherDuration = "Otra duración"
    let dashOtherDurationAccessibility = "Otra duración de tiempo extra, en formato h:mm"
    let dashGrant = "Conceder…"
    let dashQuotasTitle = "Cuotas diarias"

    func dashQuotaFieldAccessibility(day: String) -> String { "Cuota del \(day), en formato h:mm" }

    func dashQuotaStepperAccessibility(day: String, stepMinutes: Int) -> String {
        "Cuota del \(day), en pasos de \(stepMinutes) minutos"
    }

    let dashRevert = "Restablecer"
    let dashSave = "Guardar…"

    // MARK: Tableau de bord — validations et résultats

    let dashOtherDurationInvalid = "Otra duración: escríbela en formato h:mm, de 0:01 a 24:00."

    func dashExtensionGranted(hm: String) -> String { "Tiempo extra de \(hm) concedido." }

    func dashExtensionGrantedStillLocked(hm: String) -> String {
        "Tiempo extra de \(hm) concedido, pero el bloqueo sigue activo (¿toque de queda?)."
    }

    func dashCancelExtensionsTitle(hm: String) -> String { "Anular el tiempo extra de hoy (\(hm))" }

    let dashExtensionsCancelled = "Tiempo extra de hoy anulado."
    let dashQuotasInvalid =
        "Cuotas: escribe cada duración en formato h:mm, de 0:00 a 24:00. No se ha guardado nada."
    let dashSaveQuotasTitle = "Guardar las cuotas diarias"
    let dashQuotasSaved = "Cuotas guardadas."
    let dashLockWarning = "⚠️ Este cambio bloquea el Mac de inmediato."
    let dashAskCode = "Introduce el código parental para confirmar."
    let dashValidate = "Confirmar"
    let dashSending = "Enviando al Guardián…"

    // MARK: Assistant d'installation

    let setupWindowTitle = "TimeLock — instalación"
    let setupTitle = "Configurar TimeLock"
    let setupIntro = "Elige la cuenta del menor cuyo tiempo de pantalla se limitará y, después, el "
        + "código parental: solo con él se podrá levantar un bloqueo, conceder tiempo extra o "
        + "cambiar las cuotas."

    func setupQuotaNote(weekdayHM: String, weekendHM: String) -> String {
        "Cuotas diarias iniciales: \(weekdayHM) entre semana, \(weekendHM) el fin de semana. Después "
            + "se ajustan desde el Panel (el reloj de arena de la barra de menús)."
    }

    let setupChildLabel = "Menor supervisado:"
    let setupCodeLabel = "Código parental:"
    let setupConfirmLabel = "Confirmación:"
    let setupChooseAccount = "Elegir una cuenta…"
    let setupAccountAccessibility = "Cuenta del menor supervisado"
    let setupConfirmAccessibility = "Confirmación del código parental"
    let setupErrorAccessibility = "Error de entrada"
    let setupLater = "Más tarde"
    let setupConfigure = "Configurar"
    let setupConfigureAnyway = "Configurar de todos modos"

    func setupAdminWarning(account: String) -> String {
        "⚠️ «\(account)» es administrador: podrá desinstalar TimeLock. Conviértela en cuenta "
            + "estándar (Ajustes del Sistema > Usuarios y grupos)."
    }

    func setupAdminAlertTitle(account: String) -> String { "«\(account)» es administrador" }

    let setupAdminAlertText = "Una cuenta de administrador puede desinstalar TimeLock: el bloqueo "
        + "no se mantendrá. Es mejor convertirla antes en cuenta estándar."
    let setupChooseAccountError = "Elige la cuenta del menor supervisado."

    func setupCodeError(problem: String) -> String { "Código parental: \(problem)." }
}
