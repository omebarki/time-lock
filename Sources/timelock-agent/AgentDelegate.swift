import AppKit
import TimeLockCore

/// Le Bouclier : interroge le Gardien, affiche préavis et écran-bouclier.
/// Ne décide rien lui-même — si on le tue, le Gardien ferme la session.
final class AgentDelegate: NSObject, NSApplicationDelegate {
    private let shield = ShieldController()
    private let banner = BannerController()
    private var warnedThresholds = Set<Int>()
    private var confirmedChildSession = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in
            self?.poll()
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.shield.rebuildIfVisible()
        }
        poll()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        shield.isVisible ? .terminateCancel : .terminateNow
    }

    private func poll() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let response = tlSendRequest(TLRequest(cmd: "status", role: "agent"))
            DispatchQueue.main.async {
                self?.apply(response?.status)
            }
        }
    }

    private func apply(_ status: TLStatusPayload?) {
        guard let status, !status.childUser.isEmpty else { return } // Gardien absent ou non configuré

        if !confirmedChildSession {
            guard NSUserName() == status.childUser else {
                exit(0) // session du parent : rien à faire ici (exit 0 = pas de relance launchd)
            }
            confirmedChildSession = true
        }

        if status.blocked {
            shield.show(reason: status.reason ?? "quota")
            return
        }
        shield.hide()

        let remainingMinutes = status.remainingSeconds / 60
        if remainingMinutes > (status.warnAtRemainingMinutes.max() ?? 10) + 2 {
            warnedThresholds.removeAll() // nouvelle journée ou rallonge : réarmer les préavis
        }
        for threshold in status.warnAtRemainingMinutes.sorted(by: >)
        where remainingMinutes <= threshold && !warnedThresholds.contains(threshold) {
            warnedThresholds.insert(threshold)
            banner.show(text: "⏳ TimeLock — il reste \(remainingMinutes) min d'écran aujourd'hui. Pense à sauvegarder !")
        }
    }
}
