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
                messageLabel?.stringValue = tlStrings.shieldMessage(reason: reason)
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

    private func buildPanel(reason: String, size: NSSize) -> NSView {
        let root = NSView(frame: NSRect(origin: .zero, size: size))

        let title = NSTextField(labelWithString: "⏰ TimeLock")
        title.font = .systemFont(ofSize: 44, weight: .bold)
        title.textColor = .white
        title.alignment = .center

        let message = NSTextField(wrappingLabelWithString: tlStrings.shieldMessage(reason: reason))
        message.font = .systemFont(ofSize: 22)
        message.textColor = NSColor(calibratedWhite: 0.85, alpha: 1)
        message.alignment = .center
        messageLabel = message

        let hint = NSTextField(labelWithString: tlStrings.shieldHint)
        hint.font = .systemFont(ofSize: 14)
        hint.textColor = NSColor(calibratedWhite: 0.6, alpha: 1)
        hint.alignment = .center

        let field = NSSecureTextField(frame: .zero)
        field.placeholderString = tlStrings.parentCode
        field.font = .systemFont(ofSize: 20)
        field.alignment = .center
        field.target = self
        field.action = #selector(submit)
        field.widthAnchor.constraint(equalToConstant: 260).isActive = true
        codeField = field

        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        // L'ordre des entrées est celui que `submit` attend.
        popup.addItems(withTitles: Self.presetMinutes.map { tlStrings.shieldExtend(minutes: $0) } + [
            tlStrings.shieldExtendCustom,
            tlStrings.shieldUnlockDay,
            tlStrings.shieldUnlockOnly,
        ])
        popup.target = self
        popup.action = #selector(actionChanged)
        actionPopup = popup

        let duration = NSTextField(frame: .zero)
        duration.placeholderString = tlStrings.shieldDurationPlaceholder
        duration.font = .systemFont(ofSize: 16)
        duration.alignment = .center
        duration.target = self
        duration.action = #selector(submit)
        duration.widthAnchor.constraint(equalToConstant: 260).isActive = true
        duration.isHidden = true
        durationField = duration

        let button = NSButton(title: tlStrings.shieldUnlockButton, target: self, action: #selector(submit))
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

    private static let presetMinutes = [15, 30, 60]
    private static let customDurationIndex = presetMinutes.count

    @objc private func actionChanged() {
        let custom = actionPopup?.indexOfSelectedItem == Self.customDurationIndex
        durationField?.isHidden = !custom
        if custom, let duration = durationField {
            duration.window?.makeFirstResponder(duration)
        }
    }

    @objc private func submit() {
        let action: (String, Int?)
        switch actionPopup?.indexOfSelectedItem ?? Self.customDurationIndex + 2 {
        case let preset where Self.presetMinutes.indices.contains(preset):
            action = ("extend", Self.presetMinutes[preset])
        case Self.customDurationIndex:
            guard let minutes = tlParseHM(durationField?.stringValue ?? ""),
                  tlExtensionMinutesRange.contains(minutes) else {
                errorLabel?.stringValue = tlStrings.shieldInvalidDuration
                return
            }
            action = ("extend", minutes)
        case Self.customDurationIndex + 1: action = ("day", nil)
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
                        self.errorLabel?.stringValue = tlStrings.shieldStillLocked
                    } else {
                        self.hide()
                    }
                } else {
                    self.errorLabel?.stringValue = tlStrings.guardianFailure(response)
                }
            }
        }
    }
}
