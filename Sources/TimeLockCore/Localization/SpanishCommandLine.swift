import Foundation

/// `timelockctl` en espagnol. Vocabulaire : voir « Traductions » dans GLOSSARY.md. Tutoiement
/// et « el Mac », comme dans les interfaces graphiques.
struct TLSpanishCommandLine: TLCommandLineStrings {
    // MARK: Aide et erreurs

    let help = """
        timelockctl — TimeLock, control del tiempo de pantalla

        Configuración (requiere sudo):
          sudo timelockctl init [--child <cuenta>] [--weekdays <duración>] [--weekend <duración>]
                                (sin --child, un menú muestra las cuentas del Mac)
          sudo timelockctl init --assistant [--weekdays <duración>] [--weekend <duración>]
                                (la ventana del paquete de instalación: lista desplegable de
                                 cuentas y código parental)
          sudo timelockctl set-quota <mon…sun|weekdays|weekend|all> <duración>   p. ej. set-quota weekdays 2h
          sudo timelockctl set-curfew <HH:MM> <HH:MM> | off                      p. ej. set-curfew 07:30 20:30
          sudo timelockctl set-code

        Acciones (se pide el código parental):
          timelockctl extend <duración>   tiempo extra, p. ej. extend 30
          timelockctl cancel-extend       anula el tiempo extra de hoy
          timelockctl unlock-today        desbloquea hasta medianoche
          timelockctl lock-now            bloquea de inmediato (sin código)

        Consulta:
          timelockctl status

        Las duraciones se escriben 90, 1h30, 2h …   Los días: mon tue wed thu fri sat sun.
        """

    func error(_ message: String) -> String { "Error: \(message)" }

    func unknownCommand(_ command: String) -> String { "comando desconocido: \(command)" }

    let needsRoot = "este comando modifica la configuración — ejecútalo con sudo"

    // MARK: Saisies

    let inputFailed = "no se ha podido leer la entrada"
    let promptNewCode = "Nuevo código parental: "
    let promptConfirmCode = "Confirma el código: "
    let promptParentCode = "Código parental: "

    // MARK: Choix du compte de l'enfant surveillé

    let noAccounts = "no se ha encontrado ninguna cuenta de usuario"
    let chooseAccountQuestion = "¿Qué cuenta hay que supervisar?"
    let promptAccountNumber = "Número: "
    let invalidChoice = "opción no válida"

    func adminWarning(account: String) -> String {
        """
        ⚠️  «\(account)» es ADMINISTRADOR: podrá desinstalar TimeLock.
           Conviértela en cuenta estándar (Ajustes del Sistema > Usuarios y grupos).
        """
    }

    let promptContinueAnyway = "   ¿Continuar de todos modos? (s/N): "
    let yesAnswer = "s"
    let abortedForAdminAccount = "cancelado — convierte la cuenta en estándar y vuelve a ejecutar el comando"

    // MARK: Assistant d'installation

    let noGraphicalSession = "no hay ninguna sesión gráfica abierta — usa: sudo timelockctl init"

    func assistantNotFound(path: String) -> String {
        "no se encuentra el asistente (\(path)) — usa: sudo timelockctl init"
    }

    let assistantLaunchFailed = "no se ha podido abrir el asistente"
    let setupPostponed = "Configuración aplazada — cuando quieras: sudo timelockctl init --assistant"

    func assistantStopped(status: Int32) -> String { "el asistente se ha detenido (código \(status))" }

    let assistantInvalidReply = "respuesta del asistente no válida"

    // MARK: Configuration

    let configMissing = "no se encuentra la configuración — ejecuta primero: sudo timelockctl init --child <cuenta>"
    let configEncodingFailed = "no se ha podido codificar la configuración"

    func configWriteFailed(detail: String) -> String { "no se ha podido escribir la configuración: \(detail)" }

    // MARK: Gardien

    let guardianDown = "el Guardián no responde — ¿está instalado y en marcha?"
    let refused = "denegado"
    let done = "✓ Hecho."

    // MARK: status

    let statusChildLabel = "Menor supervisado: "
    let statusTodayLabel = "Hoy:               "
    let statusStateLabel = "Estado:            "
    let statusNotConfigured = "(sin configurar)"

    func statusToday(used: String, quota: String, extensions: String?) -> String {
        "\(used) usado / cuota \(quota)" + (extensions.map { " + tiempo extra \($0)" } ?? "")
    }

    let statusUnlocked = "🔓 desbloqueado por hoy"

    func statusLocked(reason: String?) -> String {
        let why: String
        switch reason {
        case "quota": why = "cuota agotada"
        case "curfew": why = "toque de queda"
        case "bypass": why = "sospecha de evasión"
        case "locked": why = "bloqueado por un padre o tutor"
        default: why = reason ?? "?"
        }
        return "🔒 bloqueado (\(why))"
    }

    func statusFree(remaining: String) -> String { "✓ libre — quedan \(remaining)" }

    let statusBypass = "⚠️  Sospecha de evasión (reinicios que el Guardián no ha visto)"

    // MARK: init

    func invalidDuration(option: String) -> String { "duración no válida para \(option)" }

    func unknownOption(_ option: String) -> String { "opción desconocida: \(option)" }

    let assistantExcludesChild =
        "--assistant y --child son incompatibles: el asistente muestra las cuentas del Mac"
    let emptyAccount = "nombre de cuenta vacío"

    func accountMissing(_ account: String) -> String { "la cuenta de macOS «\(account)» no existe" }

    func initDone(child: String, weekdayMinutes: Int, weekendMinutes: Int) -> String {
        """
        ✓ TimeLock configurado para «\(child)»: \(weekdayMinutes) min entre semana, \(weekendMinutes) min el fin de semana.
          Ajusta con set-quota / set-curfew. Estado: timelockctl status
        """
    }

    // MARK: set-quota, set-curfew, set-code, extend, lock-now

    let usageSetQuota = "uso: set-quota <mon…sun|weekdays|weekend|all> <duración>"

    func unknownDay(_ day: String) -> String { "día desconocido: \(day) (mon tue wed thu fri sat sun)" }

    func quotaSet(target: String, duration: String) -> String { "✓ Cuota \(target): \(duration)" }

    let usageSetCurfew = "uso: set-curfew <HH:MM inicio permitido> <HH:MM fin permitido> | off"
    let curfewOff = "✓ Toque de queda desactivado"

    func curfewSet(from: String, to: String) -> String {
        "✓ Mac permitido de \(from) a \(to), bloqueado fuera de ese horario"
    }

    let codeUpdated = "✓ Código parental actualizado"
    let usageExtend = "uso: extend <duración>, p. ej. extend 30 o extend 1h"
    let lockedNow = "✓ Bloqueado de inmediato (para desbloquear: código parental en el Escudo, o unlock-today)"
}
