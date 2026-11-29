import AppKit
import TimeLockCore

private final class ShieldWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// L'écran-bouclier : fenêtres noires plein écran au niveau « shielding » du système,
/// mode kiosque, saisie du code parent sur l'écran principal.
final class ShieldController: NSObject, NSTextFieldDelegate {
    private var windows: [NSWindow] = []
    private var currentReason = ""
    private var codeField: NSSecureTextField?
    private var actionPopup: NSPopUpButton?
    private var durationField: NSTextField?
    private var errorLabel: NSTextField?
    private var messageLabel: NSTextField?

    var isVisible: Bool { !windows.isEmpty }

    func show(reason: String) {
        if isVisible {
            if reason != currentReason {
                currentReason = reason
                messageLabel?.stringValue = Self.message(for: reason)
            }
            return
        }
        currentReason = reason
        buildWindows(reason: reason)
        NSApp.presentationOptions = [
            .hideDock, .hideMenuBar, .disableAppleMenu,
            .disableProcessSwitching, .disableForceQuit,
            .disableSessionTermination, .disableHideApplication,
        ]
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide() {
        guard isVisible else { return }
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        codeField = nil
        actionPopup = nil
        durationField = nil
        errorLabel = nil
        messageLabel = nil
        NSApp.presentationOptions = []
    }

    func rebuildIfVisible() {
        guard isVisible else { return }
        let reason = currentReason
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        buildWindows(reason: reason)
    }

    // MARK: - Construction

    private func buildWindows(reason: String) {
        let level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        for screen in NSScreen.screens {
            let window = ShieldWindow(contentRect: screen.frame,
                                      styleMask: .borderless,
                                      backing: .buffered,
                                      defer: false)
            window.level = level
            window.backgroundColor = NSColor(calibratedWhite: 0.07, alpha: 1)
            window.isOpaque = true
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.setFrame(screen.frame, display: true)
            if screen == NSScreen.main {
                window.contentView = buildPanel(reason: reason, size: screen.frame.size)
            }
            window.makeKeyAndOrderFront(nil)
            windows.append(window)
        }
        if let field = codeField {
            field.window?.makeFirstResponder(field)
        }
    }

    private static func message(for reason: String) -> String {
        switch reason {
        case "quota": return "Le temps d'écran d'aujourd'hui est épuisé."
        case "curfew": return "Ce n'est pas l'heure d'utiliser l'ordinateur."
        case "bypass": return "Un contournement a été détecté.\nL'ordinateur reste verrouillé jusqu'au code parent."
        case "locked": return "L'ordinateur a été verrouillé par un parent."
        default: return "Ordinateur verrouillé."
        }
    }

    private func buildPanel(reason: String, size: NSSize) -> NSView {
        let root = NSView(frame: NSRect(origin: .zero, size: size))

        let title = NSTextField(labelWithString: "⏰ TimeLock")
        title.font = .systemFont(ofSize: 44, weight: .bold)
        title.textColor = .white
        title.alignment = .center

        let message = NSTextField(wrappingLabelWithString: Self.message(for: reason))
        message.font = .systemFont(ofSize: 22)
        message.textColor = NSColor(calibratedWhite: 0.85, alpha: 1)
        message.alignment = .center
        messageLabel = message

        let hint = NSTextField(labelWithString: "Seul un parent peut déverrouiller :")
        hint.font = .systemFont(ofSize: 14)
        hint.textColor = NSColor(calibratedWhite: 0.6, alpha: 1)
        hint.alignment = .center

        let field = NSSecureTextField(frame: .zero)
        field.placeholderString = "Code parent"
        field.font = .systemFont(ofSize: 20)
        field.alignment = .center
        field.target = self
        field.action = #selector(submit)
        field.widthAnchor.constraint(equalToConstant: 260).isActive = true
        codeField = field

        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItems(withTitles: [
            "Rallonge de 15 min",
            "Rallonge de 30 min",
            "Rallonge d'1 heure",
            "Rallonge — autre durée…",
            "Débloquer toute la journée",
            "Déverrouiller seulement",
        ])
        popup.target = self
        popup.action = #selector(actionChanged)
        actionPopup = popup

        let duration = NSTextField(frame: .zero)
        duration.placeholderString = "Durée h:mm, ex. 0:45"
        duration.font = .systemFont(ofSize: 16)
        duration.alignment = .center
        duration.target = self
        duration.action = #selector(submit)
        duration.widthAnchor.constraint(equalToConstant: 260).isActive = true
        duration.isHidden = true
        durationField = duration

        let button = NSButton(title: "Déverrouiller", target: self, action: #selector(submit))
        button.bezelStyle = .rounded
        button.keyEquivalent = "\r"

        let error = NSTextField(labelWithString: " ")
        error.font = .systemFont(ofSize: 14, weight: .semibold)
        error.textColor = .systemRed
        error.alignment = .center
        errorLabel = error

        let stack = NSStackView(views: [title, message, hint, field, popup, duration, button, error])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: root.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 560),
        ])
        return root
    }

    // MARK: - Déverrouillage

    private static let customDurationIndex = 3

    @objc private func actionChanged() {
        let custom = actionPopup?.indexOfSelectedItem == Self.customDurationIndex
        durationField?.isHidden = !custom
        if custom, let duration = durationField {
            duration.window?.makeFirstResponder(duration)
        }
    }

    @objc private func submit() {
        let action: (String, Int?)
        switch actionPopup?.indexOfSelectedItem ?? 5 {
        case 0: action = ("extend", 15)
        case 1: action = ("extend", 30)
        case 2: action = ("extend", 60)
        case Self.customDurationIndex:
            guard let minutes = tlParseHM(durationField?.stringValue ?? ""),
                  tlExtensionMinutesRange.contains(minutes) else {
                errorLabel?.stringValue = "Durée invalide — format h:mm, de 0:01 à 24:00"
                return
            }
            action = ("extend", minutes)
        case 4: action = ("day", nil)
        default: action = ("clear", nil)
        }
        guard let code = codeField?.stringValue, !code.isEmpty else {
            if let field = codeField { field.window?.makeFirstResponder(field) }
            return
        }
        errorLabel?.stringValue = "…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let response = tlSendRequest(TLRequest(cmd: "verify", role: "agent", code: code,
                                                   action: action.0, minutes: action.1))
            DispatchQueue.main.async {
                guard let self else { return }
                self.codeField?.stringValue = ""
                if let response, response.ok {
                    if response.status?.blocked == true {
                        // Code accepté mais toujours verrouillé (ex. couvre-feu sans rallonge applicable)
                        self.errorLabel?.stringValue = "Code accepté — mais le verrouillage reste actif (couvre-feu ?)"
                    } else {
                        self.hide()
                    }
                } else {
                    self.errorLabel?.stringValue = response?.error ?? "Le Gardien ne répond pas"
                }
            }
        }
    }
}
