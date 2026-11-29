import AppKit
import TimeLockCore

/// L'icône du Tableau de bord : sablier + temps restant, clic = ouvrir la fenêtre.
final class MenuDelegate: NSObject, NSApplicationDelegate {
    private let pollInterval: TimeInterval = 10
    private var statusItem: NSStatusItem?
    private let dashboard = DashboardController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.imagePosition = .imageLeading
            button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            button.target = self
            button.action = #selector(iconClicked)
        }
        statusItem = item
        apply(nil)

        dashboard.onStatusChanged = { [weak self] status in self?.apply(status) }

        Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.poll()
        }
        poll()
    }

    @objc private func iconClicked() {
        dashboard.toggle()
        poll()
    }

    private func poll() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let response = tlSendRequest(TLRequest(cmd: "status", role: "menu"))
            DispatchQueue.main.async {
                self?.apply(response?.status)
            }
        }
    }

    private func apply(_ status: TLStatusPayload?) {
        dashboard.update(status)
        guard let button = statusItem?.button else { return }

        guard let status, !status.childUser.isEmpty else {
            button.image = Self.symbol("exclamationmark.triangle")
            button.title = ""
            button.toolTip = status == nil ? "TimeLock — le Gardien ne répond pas"
                                           : "TimeLock — pas encore configuré"
            return
        }
        button.image = Self.symbol("hourglass")
        if status.unlockedForDay {
            button.title = " ∞"
            button.toolTip = "TimeLock — \(status.childUser) : débloqué pour la journée"
        } else {
            let remaining = tlFormatHM(minutes: status.remainingSeconds / 60)
            button.title = " \(remaining)"
            button.toolTip = "TimeLock — \(status.childUser) : il reste \(remaining) aujourd'hui"
        }
    }

    private static func symbol(_ name: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "TimeLock")
        image?.isTemplate = true
        return image
    }
}
