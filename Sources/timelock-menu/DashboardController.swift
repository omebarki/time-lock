import AppKit
import TimeLockCore

/// La fenêtre du Tableau de bord : état du jour et quotas journaliers lisibles par tous ;
/// rallonge, annulation des rallonges et réglage des quotas sous code parent.
/// Le code est demandé à chaque validation et n'est jamais conservé.
final class DashboardController: NSObject, NSTextFieldDelegate {
    /// Appelé avec l'état renvoyé par le Gardien après une action réussie.
    var onStatusChanged: ((TLStatusPayload) -> Void)?

    private var window: NSWindow?
    private var status: TLStatusPayload?
    /// Vrai dès qu'un quota a été modifié à la main : le rafraîchissement n'écrase plus les champs.
    private var quotasDirty = false
    private var busy = false

    private let todayLabel = NSTextField(labelWithString: "")
    private let usageLabel = NSTextField(labelWithString: "")
    private let remainingLabel = NSTextField(labelWithString: "")
    private let stateLabel = NSTextField(labelWithString: "")
    private let extensionField = NSTextField(frame: .zero)
    private let grantButton = NSButton(title: "Accorder…", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Annuler les rallonges…", target: nil, action: nil)
    private var dayLabels: [String: NSTextField] = [:]
    private var quotaFields: [String: NSTextField] = [:]
    private let saveButton = NSButton(title: "Enregistrer…", target: nil, action: nil)
    private let feedbackLabel = NSTextField(wrappingLabelWithString: " ")

    // MARK: - Ouverture

    func toggle() {
        let window = self.window ?? buildWindow()
        if window.isVisible && window.isKeyWindow {
            window.orderOut(nil)
            return
        }
        if !window.isVisible {
            // Réouverture : on repart des valeurs du Gardien, pas d'une saisie abandonnée.
            quotasDirty = false
            extensionField.stringValue = ""
            showFeedback(" ", isError: false)
            window.center()
            refresh()
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func update(_ status: TLStatusPayload?) {
        self.status = status
        if window != nil { refresh() }
    }

    // MARK: - Construction

    private func buildWindow() -> NSWindow {
        let digits = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)

        todayLabel.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        usageLabel.font = digits
        remainingLabel.font = digits
        stateLabel.textColor = .secondaryLabelColor

        extensionField.placeholderString = "0:30"
        extensionField.alignment = .center
        extensionField.font = digits
        extensionField.delegate = self
        extensionField.widthAnchor.constraint(equalToConstant: 64).isActive = true
        grantButton.target = self
        grantButton.action = #selector(grantExtension)
        cancelButton.target = self
        cancelButton.action = #selector(cancelExtensions)
        let extensionRow = NSStackView(views: [NSTextField(labelWithString: "Rallonge"),
                                               extensionField, grantButton])
        extensionRow.orientation = .horizontal
        extensionRow.spacing = 8
        extensionRow.alignment = .firstBaseline

        let separator = NSBox()
        separator.boxType = .separator

        let quotasTitle = NSTextField(labelWithString: "Quotas journaliers")
        quotasTitle.font = .boldSystemFont(ofSize: NSFont.systemFontSize)

        var rows: [[NSView]] = []
        for key in tlDayKeys {
            let label = NSTextField(labelWithString: "")
            let field = NSTextField(frame: .zero)
            field.placeholderString = "h:mm"
            field.alignment = .center
            field.font = digits
            field.delegate = self
            field.widthAnchor.constraint(equalToConstant: 64).isActive = true
            dayLabels[key] = label
            quotaFields[key] = field
            rows.append([label, field])
        }
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 6
        grid.columnSpacing = 12
        grid.column(at: 0).width = 110
        grid.rowAlignment = .firstBaseline

        saveButton.target = self
        saveButton.action = #selector(saveQuotas)
        let saveSpacer = NSView()
        saveSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let saveRow = NSStackView(views: [saveSpacer, saveButton])
        saveRow.orientation = .horizontal

        feedbackLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        feedbackLabel.preferredMaxLayoutWidth = 300
        // Hauteur réservée pour deux lignes : la fenêtre ne change jamais de taille.
        feedbackLabel.maximumNumberOfLines = 2
        feedbackLabel.heightAnchor.constraint(equalToConstant: 30).isActive = true

        let stack = NSStackView(views: [todayLabel, usageLabel, remainingLabel, stateLabel,
                                        extensionRow, cancelButton, separator,
                                        quotasTitle, grid, saveRow, feedbackLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(16, after: stateLabel)
        stack.setCustomSpacing(14, after: cancelButton)
        stack.setCustomSpacing(14, after: separator)
        stack.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 16, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.widthAnchor.constraint(equalToConstant: 340),
            separator.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40),
            saveRow.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40),
            feedbackLabel.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40),
        ])

        let newWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 480),
                                 styleMask: [.titled, .closable],
                                 backing: .buffered,
                                 defer: false)
        newWindow.title = "TimeLock"
        newWindow.isReleasedWhenClosed = false
        newWindow.contentView = content
        window = newWindow
        return newWindow
    }

    // MARK: - Affichage

    private func refresh() {
        let todayKey = tlWeekdayKey()
        for key in tlDayKeys {
            let name = (tlDayNamesFR[key] ?? key).capitalized
            let isToday = key == todayKey
            dayLabels[key]?.stringValue = isToday ? "▸ \(name)" : "   \(name)"
            dayLabels[key]?.font = isToday ? .boldSystemFont(ofSize: NSFont.systemFontSize)
                                           : .systemFont(ofSize: NSFont.systemFontSize)
        }
        todayLabel.stringValue = "Aujourd'hui (\(tlDayNamesFR[todayKey] ?? todayKey))"

        guard let status, !status.childUser.isEmpty else {
            window?.title = "TimeLock"
            usageLabel.stringValue = "Utilisé —   ·   Quota —"
            remainingLabel.stringValue = "Rallonges —   ·   Restant —"
            stateLabel.stringValue = status == nil
                ? "Le Gardien ne répond pas."
                : "Pas encore configuré : sudo timelockctl init"
            setControlsEnabled(false)
            return
        }

        window?.title = "TimeLock — \(status.childUser)"
        let hm: (Int) -> String = { tlFormatHM(minutes: $0 / 60) }
        usageLabel.stringValue = "Utilisé \(hm(status.usedSeconds))   ·   Quota \(hm(status.quotaSeconds))"
        remainingLabel.stringValue = "Rallonges \(hm(status.extensionSeconds))   ·   Restant "
            + (status.unlockedForDay ? "∞" : hm(status.remainingSeconds))
        stateLabel.stringValue = Self.stateText(status)

        if !quotasDirty, let weekly = status.weeklyQuotaMinutes {
            for key in tlDayKeys {
                quotaFields[key]?.stringValue = weekly[key].map { tlFormatHM(minutes: $0) } ?? ""
                quotaFields[key]?.textColor = .labelColor
            }
        }
        setControlsEnabled(!busy)
    }

    private static func stateText(_ status: TLStatusPayload) -> String {
        if status.unlockedForDay { return "Débloqué pour la journée" }
        guard status.blocked else { return "Libre" }
        let reasons = ["quota": "quota épuisé", "curfew": "couvre-feu",
                       "bypass": "contournement suspecté", "locked": "verrouillage immédiat"]
        return "Verrouillé — \(reasons[status.reason ?? ""] ?? "raison inconnue")"
    }

    private func setControlsEnabled(_ enabled: Bool) {
        extensionField.isEnabled = enabled
        grantButton.isEnabled = enabled
        cancelButton.isEnabled = enabled && (status?.extensionSeconds ?? 0) > 0
        saveButton.isEnabled = enabled
        quotaFields.values.forEach { $0.isEnabled = enabled }
    }

    private func showFeedback(_ text: String, isError: Bool) {
        feedbackLabel.stringValue = text
        feedbackLabel.textColor = isError ? .systemRed : .systemGreen
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        field.textColor = .labelColor
        if quotaFields.values.contains(where: { $0 === field }) {
            quotasDirty = true
        }
    }

    // MARK: - Actions

    /// Vrai si, avec ce total autorisé, le verrouillage tombe dès la validation.
    private func wouldLockNow(allowedSeconds: Int) -> Bool {
        guard let status, !status.blocked, !status.unlockedForDay else { return false }
        return status.usedSeconds >= allowedSeconds
    }

    @objc private func grantExtension() {
        guard let minutes = tlParseHM(extensionField.stringValue),
              tlExtensionMinutesRange.contains(minutes) else {
            extensionField.textColor = .systemRed
            showFeedback("Rallonge : format h:mm, de 0:01 à 24:00.", isError: true)
            return
        }
        let label = tlFormatHM(minutes: minutes)
        askCode(title: "Accorder une rallonge de \(label)", warning: nil) { [weak self] code in
            self?.send(TLRequest(cmd: "verify", role: "menu", code: code,
                                 action: "extend", minutes: minutes)) { status in
                self?.extensionField.stringValue = ""
                return status.blocked
                    ? "Rallonge de \(label) accordée — mais le verrouillage reste actif (couvre-feu ?)"
                    : "✓ Rallonge de \(label) accordée."
            }
        }
    }

    @objc private func cancelExtensions() {
        guard let status else { return }
        let lockWarning = wouldLockNow(allowedSeconds: status.quotaSeconds)
        askCode(title: "Annuler les rallonges du jour (\(tlFormatHM(minutes: status.extensionSeconds / 60)))",
                warning: lockWarning ? Self.lockWarningText : nil) { [weak self] code in
            self?.send(TLRequest(cmd: "verify", role: "menu", code: code,
                                 action: "cancel-extend")) { _ in
                "✓ Rallonges du jour annulées."
            }
        }
    }

    @objc private func saveQuotas() {
        var quotas: [String: Int] = [:]
        var invalid = false
        for key in tlDayKeys {
            guard let field = quotaFields[key] else { continue }
            if let minutes = tlParseHM(field.stringValue), tlQuotaMinutesRange.contains(minutes) {
                quotas[key] = minutes
                field.textColor = .labelColor
            } else {
                field.textColor = .systemRed
                invalid = true
            }
        }
        guard !invalid, tlQuotasAreValid(quotas) else {
            showFeedback("Quotas : format h:mm, de 0:00 à 24:00. Rien n'a été enregistré.", isError: true)
            return
        }
        let todayAllowed = (quotas[tlWeekdayKey()] ?? 0) * 60 + (status?.extensionSeconds ?? 0)
        askCode(title: "Enregistrer les quotas journaliers",
                warning: wouldLockNow(allowedSeconds: todayAllowed) ? Self.lockWarningText : nil) { [weak self] code in
            self?.send(TLRequest(cmd: "verify", role: "menu", code: code,
                                 action: "set-quotas", quotas: quotas)) { _ in
                self?.quotasDirty = false
                return "✓ Quotas enregistrés."
            }
        }
    }

    private static let lockWarningText = "⚠️ Ce réglage verrouille l'ordinateur immédiatement."

    /// Demande le code parent pour une validation. Le code n'est transmis qu'à `then`, jamais gardé.
    private func askCode(title: String, warning: String?, then: @escaping (String) -> Void) {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = [warning, "Saisissez le code parent pour valider."]
            .compactMap { $0 }.joined(separator: "\n\n")
        alert.addButton(withTitle: "Valider")
        alert.addButton(withTitle: "Annuler")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 230, height: 24))
        field.placeholderString = "Code parent"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { response in
            let code = field.stringValue
            field.stringValue = ""
            guard response == .alertFirstButtonReturn, !code.isEmpty else { return }
            then(code)
        }
    }

    /// Envoie une demande au Gardien ; `success` rend le message à afficher si elle est acceptée.
    private func send(_ request: TLRequest, success: @escaping (TLStatusPayload) -> String) {
        busy = true
        setControlsEnabled(false)
        showFeedback("…", isError: false)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let response = tlSendRequest(request)
            DispatchQueue.main.async {
                guard let self else { return }
                self.busy = false
                if let response, response.ok, let newStatus = response.status {
                    let message = success(newStatus)
                    self.showFeedback(message, isError: false)
                    self.onStatusChanged?(newStatus)
                } else {
                    self.showFeedback(response?.error ?? "Le Gardien ne répond pas.", isError: true)
                    self.refresh()
                }
            }
        }
    }
}
