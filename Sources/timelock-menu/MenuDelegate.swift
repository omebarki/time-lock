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
        NSApp.mainMenu = Self.keyboardMenu()
        apply(nil)

        dashboard.onStatusChanged = { [weak self] status in self?.apply(status) }

        Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.poll()
        }
        poll()
    }

    @objc private func iconClicked() {
        dashboard.toggle(anchor: statusItem?.button?.window?.frame)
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
            button.toolTip = status == nil ? tlStrings.menuTooltipUnreachable
                                           : tlStrings.menuTooltipNotConfigured
            return
        }
        button.image = Self.symbol("hourglass")
        if status.unlockedForDay {
            button.title = " ∞"
            button.toolTip = tlStrings.menuTooltipUnlocked(child: status.childUser)
        } else {
            let remaining = tlFormatHM(minutes: status.remainingSeconds / 60)
            button.title = " \(remaining)"
            button.toolTip = tlStrings.menuTooltipRemaining(child: status.childUser, hm: remaining)
        }
    }

    /// Une app sans barre de menus n'a aucun raccourci clavier : ce menu, jamais affiché,
    /// rend ⌘V (coller le code parent), ⌘C, ⌘X, ⌘A et ⌘W à la fenêtre et à ses feuilles.
    private static func keyboardMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: tlStrings.menuClose, action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        menu.addItem(withTitle: tlStrings.menuCut, action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        menu.addItem(withTitle: tlStrings.menuCopy, action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(withTitle: tlStrings.menuPaste, action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        menu.addItem(withTitle: tlStrings.menuSelectAll, action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let root = NSMenu()
        let item = NSMenuItem()
        item.submenu = menu
        root.addItem(item)
        return root
    }

    private static func symbol(_ name: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "TimeLock")
        image?.isTemplate = true
        return image
    }
}
